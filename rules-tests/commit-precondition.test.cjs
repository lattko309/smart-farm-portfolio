const assert = require("node:assert/strict");

const PROJECT_ID = "demo-smart-farm";

const DATABASE =
  "projects/" + PROJECT_ID + "/databases/(default)";

const BASE_URL =
  "http://127.0.0.1:8080/v1/" + DATABASE;

const DOC_NAME =
  DATABASE + "/documents/preconditionTests/atomic-commit";

const DOC_URL =
  BASE_URL + "/documents/preconditionTests/atomic-commit";

const COMMIT_URL =
  BASE_URL + "/documents:commit";

const headers = {
  "Content-Type": "application/json",
  Authorization: "Bearer owner",
};

async function readDocument() {
  const response = await fetch(DOC_URL, {
    headers,
  });

  assert.equal(response.status, 200);

  return response.json();
}

async function patch(fields, params = "") {
  return fetch(DOC_URL + params, {
    method: "PATCH",
    headers,
    body: JSON.stringify({ fields }),
  });
}

async function atomicCommit(updateTime) {
  const payload = {
    writes: [
      {
        update: {
          name: DOC_NAME,
          fields: {
            manualPumpHandledId: {
              stringValue: "atomic-test-001",
            },
            pumpStatus: {
              booleanValue: true,
            },
          },
        },

        updateMask: {
          fieldPaths: [
            "manualPumpHandledId",
            "pumpStatus",
          ],
        },

        currentDocument: {
          updateTime: updateTime,
        },
      },
    ],
  };

  return fetch(COMMIT_URL, {
    method: "POST",
    headers,
    body: JSON.stringify(payload),
  });
}

async function main() {
  let passed = 0;

  try {
    // Test 1: Create test document

    const seed = await patch({
      manualPumpRequestId: {
        stringValue: "atomic-test-001",
      },
      manualPumpHandledId: {
        stringValue: "idle",
      },
      pumpStatus: {
        booleanValue: false,
      },
      revision: {
        integerValue: "1",
      },
    });

    assert.equal(seed.status, 200);

    console.log("PASS: Test Document Created");
    passed++;

    // Test 2: Read original timestamp

    const first = await readDocument();
    const oldTime = first.updateTime;

    assert.ok(oldTime);

    console.log("T1:", oldTime);
    console.log("PASS: Original UpdateTime");
    passed++;

    // Test 3: Modify document

    const changed = await patch(
      {
        revision: {
          integerValue: "2",
        },
      },
      "?updateMask.fieldPaths=revision"
    );

    assert.equal(changed.status, 200);

    const second = await readDocument();

    assert.notEqual(
      oldTime,
      second.updateTime
    );

    console.log("T2:", second.updateTime);
    console.log("PASS: Document Changed");
    passed++;

    // Test 4: Stale atomic commit

    const stale = await atomicCommit(oldTime);
    const staleBody = await stale.json();

    console.log("Stale HTTP Status:", stale.status);
    console.log("Stale Response:", staleBody);

    assert.equal(stale.ok, false);

    assert.equal(
      staleBody.error?.status,
      "FAILED_PRECONDITION"
    );

    console.log("PASS: Stale Commit Rejected");
    passed++;

    // Test 5: Verify unchanged document

    const rejected = await readDocument();

    assert.equal(
      rejected.fields.pumpStatus.booleanValue,
      false
    );

    assert.equal(
      rejected.fields.manualPumpHandledId.stringValue,
      "idle"
    );

    console.log("PASS: Rejected Commit Changed Nothing");
    passed++;

    // Test 6: Valid atomic commit

    const valid = await atomicCommit(
      rejected.updateTime
    );

    const validBody = await valid.json();

    console.log("Valid HTTP Status:", valid.status);
    console.log("Valid Response:", validBody);

    assert.equal(valid.status, 200);

    console.log("PASS: Current Commit Accepted");
    passed++;

    // Test 7: Verify both fields

    const final = await readDocument();

    assert.equal(
      final.fields.pumpStatus.booleanValue,
      true
    );

    assert.equal(
      final.fields.manualPumpHandledId.stringValue,
      "atomic-test-001"
    );

    console.log("PASS: Both Fields Updated");
    passed++;

    console.log("========================");
    console.log("Passed:", passed);
    console.log("Failed:", 7 - passed);
    console.log("Total: 7");

  } finally {

    const cleanup = await fetch(DOC_URL, {
      method: "DELETE",
      headers,
    });

    console.log(
      "Cleanup HTTP Status:",
      cleanup.status
    );
  }
}

main().catch((error) => {
  console.error("TEST FAILED:", error);
  process.exitCode = 1;
});