"""Private, operator-provisioned single-host goal admission. No provisioning API."""
from __future__ import annotations
import ctypes
import datetime as dt
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import sys
import threading
import time
import uuid

LIMIT = 8 * 1024 * 1024
ID = r'[A-Za-z0-9_-]{1,128}'
HEX = r'[0-9a-f]{64}'
POLICY = ('goal_id', 'project_root', 'authorization', 'acceptance', 'started_at',
          'deadline_at', 'attempt_ceiling')
KEYS = set(POLICY) | {'schema', 'policy_sha256', 'last_admitted_at', 'attempts'}
ATTEMPT = {'attempt_id', 'parent_attempt_id', 'broker_instance_id', 'task_id',
           'role', 'reserved_at', 'policy_sha256', 'terminal'}
ROLES = {'architect', 'foreman', 'coder', 'explore', 'code-reviewer'}


def require(ok, message):
    if not ok:
        raise ValueError('Goal admission: ' + message)


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=True).encode()


def policy_digest(state):
    return hashlib.sha256(canonical({k: state[k] for k in POLICY})).hexdigest()


def stamp(now):
    return dt.datetime.fromtimestamp(now, dt.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')


def timestamp(value):
    require(isinstance(value, str) and re.fullmatch(r'\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ', value),
            'noncanonical UTC timestamp')
    parsed = dt.datetime.strptime(value, '%Y-%m-%dT%H:%M:%SZ').replace(tzinfo=dt.timezone.utc)
    require(parsed.strftime('%Y-%m-%dT%H:%M:%SZ') == value, 'noncanonical UTC timestamp')
    return parsed.timestamp()


def identifier(value):
    return isinstance(value, str) and re.fullmatch(ID, value) is not None


def digest(value):
    return isinstance(value, str) and re.fullmatch(HEX, value) is not None


def unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, 'duplicate JSON key')
        result[key] = value
    return result


def open_directory(path):
    """Walk from / without following any component, returning a pinned descriptor."""
    path = Path(path)
    require(path.is_absolute() and '..' not in path.parts, 'absolute canonical path required')
    fd = os.open('/', os.O_RDONLY | os.O_DIRECTORY)
    try:
        for part in path.parts[1:]:
            nxt = os.open(part, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=fd)
            os.close(fd)
            fd = nxt
        info = os.fstat(fd)
        require(info.st_uid == os.getuid() and stat.S_IMODE(info.st_mode) == 0o700,
                'directory must be owner-owned 0700')
        return fd
    except BaseException:
        os.close(fd)
        raise


def read_private(parent, name):
    fd = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=parent)
    try:
        info = os.fstat(fd)
        require(stat.S_ISREG(info.st_mode) and info.st_nlink == 1
                and info.st_uid == os.getuid() and stat.S_IMODE(info.st_mode) == 0o600
                and info.st_size <= LIMIT, 'unsafe private file')
        with os.fdopen(os.dup(fd), 'rb') as stream:
            raw = stream.read(LIMIT + 1)
        require(len(raw) <= LIMIT, 'private input too large')
        return raw, info
    finally:
        os.close(fd)


def local_filesystem(fd):
    """Only explicitly recognized local filesystems; unknown/network types fail closed."""
    libc = ctypes.CDLL(None, use_errno=True)
    buffer = ctypes.create_string_buffer(4096)
    require(libc.fstatfs(fd, ctypes.byref(buffer)) == 0, 'cannot identify filesystem')
    if sys.platform == 'darwin':
        # Darwin statfs: four uint32, five uint64, fsid[2], uid, type, flags,
        # subtype, then f_fstypename[16] at byte 72.
        name = buffer.raw[72:88].split(b'\0', 1)[0]
        require(name in {b'apfs', b'hfs'}, 'unsupported local filesystem')
    elif sys.platform.startswith('linux'):
        kind = ctypes.c_long.from_buffer(buffer).value
        require(kind in {0xEF53, 0x58465342, 0x9123683E, 0x794c7630},
                'unsupported local filesystem')
    else:
        require(False, 'unsupported locking/durability platform')


class Permit:
    __slots__ = ('_owner', '_attempt', '_used')
    def __init__(self, owner, attempt):
        self._owner, self._attempt, self._used = owner, attempt, False

    def __reduce__(self):
        raise TypeError('Goal permits are process-local')


class Goal:
    def __init__(self, reference, goal_id, expected_policy, project_root):
        require(identifier(goal_id) and digest(expected_policy), 'invalid expected identity')
        path = Path(reference)
        require(path.is_absolute() and path.name == 'state.json', 'expected existing state.json')
        self.root = Path(project_root).resolve(strict=True)
        require(str(self.root) == str(project_root), 'noncanonical project root')
        require(not path.is_relative_to(self.root), 'goal storage inside worktree')
        self.path, self.goal_id, self.expected = path, goal_id, expected_policy
        self.fd = open_directory(path.parent)
        self.lockfd = None
        self.mutex = threading.RLock()
        self.pid = os.getpid()
        self.instance = uuid.uuid4().hex
        self.poisoned = False
        self.issued = {}
        try:
            local_filesystem(self.fd)
            self.directory = os.fstat(self.fd)
            _, info = read_private(self.fd, 'lock')
            self.lockfd = os.open('lock', os.O_RDWR | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=self.fd)
            actual = os.fstat(self.lockfd)
            require((info.st_dev, info.st_ino) == (actual.st_dev, actual.st_ino), 'lock changed')
            self.lock_identity = (actual.st_dev, actual.st_ino)
            with self.mutex:
                fcntl.flock(self.lockfd, fcntl.LOCK_EX)
                try:
                    state = self._load()
                    self._active(state)
                    self.authorization = state['authorization']
                    self.started = state['started_at']
                    self.deadline = state['deadline_at']
                    self.ceiling = state['attempt_ceiling']
                    self.count = len(state['attempts'])
                    self.monotonic_deadline = time.monotonic() + (timestamp(self.deadline) - time.time())
                finally:
                    fcntl.flock(self.lockfd, fcntl.LOCK_UN)
        except BaseException:
            self.close()
            raise

    def close(self):
        if self.lockfd is not None:
            os.close(self.lockfd)
            self.lockfd = None
        if self.fd is not None:
            os.close(self.fd)
            self.fd = None

    def _identity(self):
        require(os.getpid() == self.pid and not self.poisoned, 'revoked controller')
        parent = open_directory(self.path.parent)
        try:
            actual = os.fstat(parent)
            require((actual.st_dev, actual.st_ino) == (self.directory.st_dev, self.directory.st_ino),
                    'goal directory changed')
        finally:
            os.close(parent)
        _, lock = read_private(self.fd, 'lock')
        require((lock.st_dev, lock.st_ino) == self.lock_identity, 'stable lock changed')

    def _reference(self, value, hash_key):
        require(isinstance(value, dict) and set(value) == {'reference', hash_key}
                and isinstance(value['reference'], str) and digest(value[hash_key]), 'invalid provenance')
        path = Path(value['reference'])
        require(path.is_absolute() and not path.is_relative_to(self.root), 'unsafe provenance reference')
        parent = open_directory(path.parent)
        try:
            raw, _ = read_private(parent, path.name)
            require(hashlib.sha256(raw).hexdigest() == value[hash_key], 'provenance bytes changed')
        finally:
            os.close(parent)

    def _load(self):
        self._identity()
        raw, _ = read_private(self.fd, 'state.json')
        state = json.loads(raw, object_pairs_hook=unique)
        require(isinstance(state, dict) and set(state) == KEYS
                and type(state['schema']) is int and state['schema'] == 1, 'invalid state schema')
        require(state['goal_id'] == self.goal_id and state['project_root'] == str(self.root),
                'goal/root mismatch')
        require(type(state['attempt_ceiling']) is int and state['attempt_ceiling'] > 0, 'invalid ceiling')
        require(digest(state['policy_sha256']) and state['policy_sha256'] == self.expected
                and policy_digest(state) == self.expected, 'immutable policy mismatch')
        self._reference(state['authorization'], 'provenance_sha256')
        self._reference(state['acceptance'], 'sha256')
        start, end = timestamp(state['started_at']), timestamp(state['deadline_at'])
        require(start < end, 'invalid envelope')
        attempts = state['attempts']
        require(isinstance(attempts, list) and len(attempts) <= state['attempt_ceiling'], 'invalid reservations')
        seen, previous = set(), None
        for index, record in enumerate(attempts):
            require(isinstance(record, dict) and set(record) == ATTEMPT, 'invalid reservation fields')
            ident, parent = record['attempt_id'], record['parent_attempt_id']
            require(identifier(ident) and ident not in seen and
                    ((index == 0 and parent is None) or (identifier(parent) and parent in seen)),
                    'replay/invalid lineage')
            require(identifier(record['broker_instance_id']) and
                    (record['task_id'] is None or identifier(record['task_id'])) and
                    isinstance(record['role'], str) and record['role'] in ROLES and record['policy_sha256'] == self.expected, 'invalid reservation')
            reserved = timestamp(record['reserved_at'])
            require(start <= reserved < end and (previous is None or reserved >= previous),
                    'reservation clock rollback')
            terminal = record['terminal']
            if terminal is not None:
                require(isinstance(terminal, dict) and set(terminal) ==
                        {'recorded_at', 'transport_status', 'task_status', 'audit_sha256'}, 'invalid terminal')
                require(timestamp(terminal['recorded_at']) >= reserved and
                        terminal['transport_status'] in {'completed', 'failed', 'interrupted', 'timed_out', 'unknown'}
                        and terminal['task_status'] in {'succeeded', 'failed', 'incomplete', 'unverified'}
                        and (terminal['audit_sha256'] is None or digest(terminal['audit_sha256'])),
                        'invalid terminal values')
            seen.add(ident)
            previous = reserved
        require((not attempts and state['last_admitted_at'] is None) or
                (bool(attempts) and state['last_admitted_at'] == attempts[-1]['reserved_at']),
                'admission history mismatch')
        return state

    def _active(self, state):
        now = time.time()
        require(timestamp(state['started_at']) <= now < timestamp(state['deadline_at']), 'outside original envelope')
        require(state['last_admitted_at'] is None or now >= timestamp(state['last_admitted_at']),
                'wall clock rollback')
        if hasattr(self, 'monotonic_deadline'):
            require(time.monotonic() < self.monotonic_deadline, 'monotonic deadline expired')

    def assert_active(self):
        with self.mutex:
            require(os.getpid() == self.pid and not self.poisoned, 'revoked controller')
            require(time.monotonic() < self.monotonic_deadline and
                    time.time() < timestamp(self.deadline), 'original deadline expired')

    def remaining(self):
        self.assert_active()
        return min(self.monotonic_deadline - time.monotonic(), timestamp(self.deadline) - time.time())

    def _persist(self, state):
        raw = canonical(state)
        require(len(raw) <= LIMIT, 'state capacity exceeded')
        temporary = '.reservation-' + uuid.uuid4().hex
        try:
            fd = os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=self.fd)
            with os.fdopen(fd, 'wb') as stream:
                stream.write(raw)
                stream.flush()
                os.fsync(stream.fileno())
            self._identity()
            os.replace(temporary, 'state.json', src_dir_fd=self.fd, dst_dir_fd=self.fd)
            os.fsync(self.fd)
        except BaseException:
            self.poisoned = True
            raise
        finally:
            try:
                os.unlink(temporary, dir_fd=self.fd)
            except FileNotFoundError:
                pass

    def reserve(self, attempt_id, parent_attempt_id, role, task_id=None):
        require(identifier(attempt_id) and role in ROLES and
                (parent_attempt_id is None or identifier(parent_attempt_id)) and
                (task_id is None or identifier(task_id)), 'invalid reservation request')
        with self.mutex:
            fcntl.flock(self.lockfd, fcntl.LOCK_EX)
            try:
                state = self._load()
                self._active(state)  # Recheck after waiting for the stable lock.
                attempts = state['attempts']
                require(attempt_id not in {a['attempt_id'] for a in attempts}, 'attempt replay')
                require(len(attempts) < state['attempt_ceiling'], 'attempt ceiling exhausted')
                require((not attempts and parent_attempt_id is None) or
                        parent_attempt_id in {a['attempt_id'] for a in attempts}, 'unknown/missing parent')
                record = dict(attempt_id=attempt_id, parent_attempt_id=parent_attempt_id,
                              broker_instance_id=self.instance, task_id=task_id, role=role,
                              reserved_at=stamp(time.time()), policy_sha256=self.expected, terminal=None)
                attempts.append(record)
                state['last_admitted_at'] = record['reserved_at']
                self._persist(state)
                self._active(state)  # A slow fsync never authorizes a late execution.
                self.count = len(attempts)
                permit = Permit(self, record)
                self.issued[attempt_id] = permit
                return permit
            finally:
                fcntl.flock(self.lockfd, fcntl.LOCK_UN)

    def consume(self, permit):
        with self.mutex:
            self.assert_active()
            require(type(permit) is Permit and permit._owner is self and not permit._used, 'invalid/spent permit')
            permit._used = True
            return permit._attempt['attempt_id']

    def record_terminal(self, permit, observation):
        """One-way bookkeeping only; never restores execution authority or allowance."""
        require(type(permit) is Permit and permit._owner is self and
                self.issued.get(permit._attempt['attempt_id']) is permit, 'foreign terminal permit')
        require(isinstance(observation, dict) and set(observation) ==
                {'recorded_at', 'transport_status', 'task_status', 'audit_sha256'}, 'invalid terminal fields')
        with self.mutex:
            fcntl.flock(self.lockfd, fcntl.LOCK_EX)
            try:
                state = self._load()
                record = next(a for a in state['attempts'] if a['attempt_id'] == permit._attempt['attempt_id'])
                require(record['terminal'] is None or record['terminal'] == observation, 'conflicting terminal')
                require(timestamp(observation['recorded_at']) >= timestamp(record['reserved_at'])
                        and observation['transport_status'] in {'completed', 'failed', 'interrupted', 'timed_out', 'unknown'}
                        and observation['task_status'] in {'succeeded', 'failed', 'incomplete', 'unverified'}
                        and (observation['audit_sha256'] is None or digest(observation['audit_sha256'])),
                        'invalid terminal values')
                if record['terminal'] is None:
                    record['terminal'] = dict(observation)
                    self._persist(state)
            finally:
                fcntl.flock(self.lockfd, fcntl.LOCK_UN)

    def summary(self):
        with self.mutex:
            fcntl.flock(self.lockfd, fcntl.LOCK_EX)
            try:
                self.count = len(self._load()['attempts'])
            finally:
                fcntl.flock(self.lockfd, fcntl.LOCK_UN)
        return dict(schema=1, goal_id=self.goal_id, policy_sha256=self.expected,
                    started_at=self.started, deadline_at=self.deadline, attempt_ceiling=self.ceiling,
                    reserved_count=self.count, goal_enforcement='v1', admission_status='reserved')
