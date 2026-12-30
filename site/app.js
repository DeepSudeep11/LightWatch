
'use strict';

const L = window.LightWatch;
const $ = id => document.getElementById(id);
const key = 'lightwatch-faults-v1';

let records = [];

const message = (text, error = false) => {
    $('message').textContent = text;
    $('message').classList.toggle('error', error);
};

// Load existing reports from localStorage.
try {
    const raw = JSON.parse(localStorage.getItem(key) || '[]');

    if (!Array.isArray(raw)) {
        throw Error('Invalid storage');
    }

    records = raw;
} catch {
    message('Saved reports could not be loaded.', true);
}

// Save reports without changing the existing storage key.
function save(next) {
    try {
        localStorage.setItem(key, JSON.stringify(next));
        records = next;
        return true;
    } catch {
        message('Unable to save reports in this browser.', true);
        return false;
    }
}

// Populate dropdown options.
function option(el, value) {
    const o = document.createElement('option');
    o.value = value;
    o.textContent = value;
    el.append(o);
}

L.zones.forEach(x => option($('zone'), x));
L.faults.forEach(x => option($('fault'), x));

// Create table cells safely using textContent.
function cell(row, primary, secondary) {
    const td = document.createElement('td');

    td.textContent = primary;

    if (secondary) {
        const s = document.createElement('small');
        s.textContent = secondary;
        td.append(s);
    }

    row.append(td);
    return td;
}

// Display timestamps in the browser's local timezone.
const when = value => {
    const date = new Date(value);

    return Number.isNaN(date.getTime())
        ? 'Invalid date'
        : date.toLocaleString();
};

// Display all reports.
function render() {
    const stats = L.totals(records);

    Object.keys(stats).forEach(k => {
        $(k).textContent = stats[k];
    });

    const visible = L.filter(records, $('filter').value)
        .slice()
        .reverse();

    $('records').replaceChildren();
    $('empty').hidden = visible.length !== 0;

    for (const r of visible) {
        const row = document.createElement('tr');

        // Asset and zone.
        cell(row, r.asset, r.zone);

        // Fault and observation.
        cell(row, r.fault, r.details);

        // V1 reports do not contain priority.
        cell(row, r.priority || 'Not assigned');

        // Report creation time.
        cell(row, when(r.createdAt));

        // V1 reports do not contain deadlines.
        cell(
            row,
            r.deadlineAt ? when(r.deadlineAt) : 'Not assigned'
        );

        // Report status.
        const status = cell(row, '');

        const tag = document.createElement('span');
        tag.className = 'status ' + r.status;
        tag.textContent =
            r.status === 'open' ? 'Open' : 'Resolved';

        status.append(tag);

        // Resolve action.
        const action = cell(row, '');

        if (r.status === 'open') {
            const b = document.createElement('button');

            b.className = 'resolve';
            b.type = 'button';
            b.textContent = 'Resolve';
            b.setAttribute('aria-label', 'Resolve ' + r.asset);

            b.addEventListener('click', () => {
                try {
                    if (save(L.resolve(records, r.id))) {
                        message('Fault marked resolved.');
                        render();
                    }
                } catch (e) {
                    message(e.message, true);
                }
            });

            action.append(b);
        } else {
            action.textContent = '—';
        }

        $('records').append(row);
    }
}

// Generate unique report IDs.
function uniqueId() {
    return globalThis.crypto?.randomUUID?.()
        || Date.now().toString(36)
        + '-'
        + Math.random().toString(36).slice(2);
}

// Submit new fault reports.
$('fault-form').addEventListener('submit', e => {
    e.preventDefault();

    try {
        const next = L.report(
            records,
            {
                asset: $('asset').value,
                zone: $('zone').value,
                fault: $('fault').value,
                priority: $('priority').value,
                details: $('details').value
            },
            uniqueId()
        );

        if (save(next)) {
            e.target.reset();
            message('Fault report created.');
            render();
        }
    } catch (err) {
        message(err.message, true);
    }
});

// Filter reports.
$('filter').addEventListener('change', render);

// Display application version.
fetch('version.json', { cache: 'no-store' })
    .then(r => {
        if (!r.ok) {
            throw Error('Version unavailable');
        }

        return r.json();
    })
    .then(v => {
        $('version').textContent =
            v.version + ' / ' + v.commit.slice(0, 12);
    })
    .catch(() => {
        $('version').textContent = 'Version unavailable';
    });

// Initial rendering.
render();
