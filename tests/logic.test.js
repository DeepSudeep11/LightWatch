
'use strict';

const { test } = require('node:test');
const assert = require('node:assert/strict');
const L = require('../site/logic.js');

const input = {
    asset: 'sl-101',
    zone: 'North',
    fault: 'Not working',
    priority: 'Medium',
    details: 'Light stays off after dusk'
};

const now = '2030-05-20T10:00:00.000Z';

// ORIGINAL V1 TESTS (updated with valid V2 priority)

test('creates normalized open report without mutating source', () => {
    const old = [];
    const next = L.report(old, input, '1', now);

    assert.equal(old.length, 0);
    assert.equal(next[0].asset, 'SL-101');
    assert.equal(next[0].status, 'open');
    assert.equal(next[0].createdAt, now);
    assert.equal(next[0].priority, 'Medium');
    assert.equal(next[0].deadlineAt, '2030-05-21T10:00:00.000Z');
});

test('rejects duplicate open asset regardless of case', () => {
    const r = L.report([], input, '1', now);

    assert.throws(
        () => L.report(r, { ...input, asset: 'SL-101' }, '2', now),
        /already exists/
    );
});

test('allows another asset in the same zone', () => {
    const r = L.report([], input, '1', now);

    assert.equal(
        L.report(r, { ...input, asset: 'SL-102' }, '2', now).length,
        2
    );
});

test('resolves a report and permits a later report for the asset', () => {
    const r = L.resolve(
        L.report([], input, '1', now),
        '1',
        now
    );

    assert.equal(r[0].resolvedAt, now);

    const next = L.report(r, input, '2', now);

    assert.deepEqual(
        L.totals(next),
        { total: 999, open: 1, resolved: 1 }
    );
});

test('rejects invalid form inputs', () => {
    const invalidInputs = [
        { asset: '101' },
        { zone: 'Unknown' },
        { fault: 'Unknown' },
        { details: '' },
        { details: 'x'.repeat(121) }
    ];

    for (const bad of invalidInputs) {
        assert.throws(
            () => L.report([], { ...input, ...bad }, '1', now)
        );
    }
});

test('rejects duplicate report IDs and invalid report timestamps', () => {
    const r = L.report([], input, '1', now);

    assert.throws(
        () => L.report(r, { ...input, asset: 'SL-102' }, '1', now),
        /ID/
    );

    assert.throws(
        () => L.report([], input, '2', 'invalid'),
        /timestamp/
    );
});

test('filters reports and rejects unknown or resolved report resolution', () => {
    const r = L.resolve(
        L.report([], input, '1', now),
        '1',
        now
    );

    assert.equal(L.filter(r, 'resolved').length, 1);
    assert.equal(L.filter(r, 'open').length, 0);

    assert.throws(() => L.resolve(r, '1', now));
    assert.throws(() => L.resolve(r, 'missing', now));
});

// NEW V2 TESTS

test('calculates High priority deadline after 4 hours', () => {
    assert.equal(
        L.calculateDeadline(now, 'High'),
        '2030-05-20T14:00:00.000Z'
    );
});

test('calculates Medium priority deadline after 24 hours', () => {
    assert.equal(
        L.calculateDeadline(now, 'Medium'),
        '2030-05-21T10:00:00.000Z'
    );
});

test('calculates Low priority deadline after 72 hours', () => {
    assert.equal(
        L.calculateDeadline(now, 'Low'),
        '2030-05-23T10:00:00.000Z'
    );
});

test('rejects missing priority', () => {
    const { priority, ...inputWithoutPriority } = input;

    assert.throws(
        () => L.report([], inputWithoutPriority, '1', now),
        /priority/i
    );
});

test('rejects unknown priority', () => {
    assert.throws(
        () => L.report(
            [],
            { ...input, priority: 'Urgent' },
            '1',
            now
        ),
        /priority/i
    );
});

test('rejects invalid deadline timestamp', () => {
    assert.throws(
        () => L.calculateDeadline('invalid', 'High'),
        /timestamp/i
    );
});

test('rejects invalid priority in deadline calculation', () => {
    assert.throws(
        () => L.calculateDeadline(now, 'Critical'),
        /priority/i
    );
});

test('maintains compatibility with existing V1 records', () => {
    const oldRecord = {
        id: 'old-1',
        asset: 'SL-105',
        zone: 'North',
        fault: 'Not working',
        details: 'Old V1 report',
        createdAt: now,
        status: 'open'
    };

    assert.equal(L.totals([oldRecord]).total, 1);
    assert.equal(L.totals([oldRecord]).open, 1);
    assert.equal(L.filter([oldRecord], 'open').length, 1);

    const resolved = L.resolve([oldRecord], 'old-1', now);

    assert.equal(resolved[0].status, 'resolved');
    assert.equal(resolved[0].priority, undefined);
    assert.equal(resolved[0].deadlineAt, undefined);
});
