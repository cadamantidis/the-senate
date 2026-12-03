"""Operator-pinned text snapshots; no synthetic Coder write evidence."""
from __future__ import annotations
import hashlib
import json
from pathlib import Path

LIMIT = 256 * 1024
TOTAL = 8 * 1024 * 1024


class FrozenArtifacts:
    def __init__(self, path, files, goal, private):
        self.files, self.private = files, private
        self.root = files.root
        self.path = Path(path)
        raw = self._read(self.path)
        self.sha256 = hashlib.sha256(raw).hexdigest()
        manifest = self._json(raw)
        self._require(isinstance(manifest, dict) and set(manifest) ==
                      {'schema', 'manifest_id', 'goal_id', 'project_root', 'source_revision',
                       'authorization', 'artifacts'}, 'invalid manifest fields')
        self._require(type(manifest['schema']) is int and manifest['schema'] == 1
                      and private.identifier(manifest['manifest_id']) and goal is not None
                      and manifest['goal_id'] == goal.goal_id
                      and manifest['project_root'] == str(self.root)
                      and manifest['authorization'] == goal.authorization
                      and isinstance(manifest['source_revision'], str)
                      and 0 < len(manifest['source_revision']) <= 1024, 'invalid manifest identity')
        self.manifest_id = manifest['manifest_id']
        self.goal_id = manifest['goal_id']
        self.source_revision = manifest['source_revision']
        self.authorization = manifest['authorization']
        self._provenance(self.authorization, 'provenance_sha256')
        self._require(isinstance(manifest['artifacts'], list)
                      and 0 < len(manifest['artifacts']) <= 32, 'invalid artifact count')
        self.artifacts = {}
        for artifact in manifest['artifacts']:
            self._require(isinstance(artifact, dict) and set(artifact) ==
                          {'path', 'before', 'after', 'provenance'}, 'invalid artifact fields')
            path = artifact['path']
            files.parts(path)
            self._require(path not in self.artifacts, 'duplicate artifact path')
            self._text(artifact['before'], absent=True)
            self._text(artifact['after'])
            capture = self._json(self._provenance(artifact['provenance'], 'sha256'))
            # Pinned capture bytes independently bind the claimed baseline, current
            # bytes, source revision and authorization. Model prose grants nothing.
            expected = {key: manifest[key] for key in
                        ('goal_id', 'project_root', 'source_revision', 'authorization')}
            expected.update(schema=1, path=path, before=artifact['before'], after=artifact['after'])
            self._require(capture == expected and type(capture.get('schema')) is int,
                          'capture provenance mismatch')
            self.artifacts[path] = artifact
        self.refresh()

    @staticmethod
    def _require(ok, message):
        if not ok:
            raise ValueError('Frozen review: ' + message)

    def _read(self, path):
        self._require(path.is_absolute() and not path.is_relative_to(self.root), 'private path required')
        parent = self.private.open_directory(path.parent)
        try:
            raw, _ = self.private.read_private(parent, path.name)
            self._require(len(raw) <= TOTAL, 'manifest/capture too large')
            return raw
        finally:
            __import__('os').close(parent)

    def _json(self, raw):
        return json.loads(raw, object_pairs_hook=self.private.unique)

    def _provenance(self, value, hash_key):
        self._require(isinstance(value, dict) and set(value) == {'reference', hash_key}
                      and isinstance(value['reference'], str) and self.private.digest(value[hash_key]),
                      'invalid provenance')
        raw = self._read(Path(value['reference']))
        self._require(hashlib.sha256(raw).hexdigest() == value[hash_key], 'provenance digest mismatch')
        return raw

    def _text(self, value, absent=False):
        self._require(isinstance(value, dict), 'invalid text snapshot')
        if absent and value == {'state': 'absent'}:
            return
        self._require(set(value) == {'state', 'text', 'sha256'} and value['state'] == 'present'
                      and isinstance(value['text'], str) and self.private.digest(value['sha256']),
                      'unsupported text snapshot')
        raw = value['text'].encode('utf-8')
        self._require(len(raw) <= LIMIT and hashlib.sha256(raw).hexdigest() == value['sha256'],
                      'text snapshot digest mismatch')

    def refresh(self, path=None):
        self._require(hashlib.sha256(self._read(self.path)).hexdigest() == self.sha256,
                      'manifest changed')
        self._provenance(self.authorization, 'provenance_sha256')
        paths = [path] if path is not None else self.artifacts
        for name in paths:
            self._require(name in self.artifacts, 'diff outside frozen input')
            artifact = self.artifacts[name]
            self._provenance(artifact['provenance'], 'sha256')
            current = self.files.read(name)
            self._require(current == artifact['after']['text']
                          and hashlib.sha256(current.encode()).hexdigest() == artifact['after']['sha256'],
                          'current artifact drift')
        return self.artifacts[path] if path is not None else None

    def binding(self):
        return {'kind': 'frozen_review', 'manifest_id': self.manifest_id,
                'manifest_sha256': self.sha256}
