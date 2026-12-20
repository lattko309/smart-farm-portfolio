const assert = require("node:assert/strict");

const BASE_URL =
  "http://127.0.0.1:8080/v1/projects/" +
  "demo-smart-farm/databases/(default)/documents";

const DOC_URL =
  BASE_URL + "/preconditionTests/atomic-start";

const headers = {
  "Content-Type": "application/json",
  Authorization: "Bearer owner",
};

async function patch(fields, params = "") {
  return fetch(DOC_URL + params, {
    method: "PATCH",
    headers,
    body: JSON.stringify({ fields }),
  });
}

async function readDocument() {
  const response = await fetch(DOC_URL, {
    headers,
  });

  assert.equal(response.status, 200);

  return response.json();
}

async function main() {
  let passed = 0;

  try {
    // 1. Create isolated test document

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

    // 2. Read original updateTime

    const first = await readDocument();
    const oldTime = first.updateTime;

    assert.ok(oldTime);

    console.log("PASS: Original UpdateTime");
    console.log("T1:", oldTime);
    passed++;

    // 3. Change document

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
    const newTime = second.updateTime;

    assert.notEqual(oldTime, newTime);

    console.log("PASS: Document Changed");
    console.log("T2:", newTime);
    passed++;

    const claimFields = {
      manualPumpHandledId: {
        stringValue: "atomic-test-001",
      },
      pumpStatus: {
        booleanValue: true,
      },
    };

    const mask =
      "?updateMask.fieldPaths=manualPumpHandledId" +
      "&updateMask.fieldPaths=pumpStatus";

    // 4. Claim using stale updateTime

    const stale = await patch(
      claimFields,
      mask +
        "&currentDocument.updateTime=" +
        encodeURIComponent(oldTime)
    );

    const staleBody = await stale.json();

    console.log("Stale HTTP Status:", stale.status);
    console.log("Server Error:", staleBody.error?.status);

    assert.equal(stale.ok, false);

    assert.equal(
      staleBody.error?.status,
      "FAILED_PRECONDITION"
    );

    console.log("PASS: Stale Claim Rejected");
    passed++;

    // 5. Verify rejected claim changed nothing

    const rejected = await readDocument();

    assert.equal(
      rejected.fields.pumpStatus.booleanValue,
      false
    );

    assert.equal(
      rejected.fields.manualPumpHandledId.stringValue,
      "idle"
    );

    console.log("PASS: Rejected Claim Changed Nothing");
    passed++;

    // 6. Claim using current updateTime

    const validParams =
  mask +
  "&currentDocument.updateTime=" +
  rejected.updateTime;

console.log("Request URL:", DOC_URL + validParams);

const valid = await patch(
  claimFields,
  validParams
);

    console.log("========================");
console.log("VALID CLAIM DEBUG");
console.log("========================");

console.log("Expected UpdateTime:", newTime);

console.log(
  "Actual UpdateTime:",
  rejected.updateTime
);

console.log(
  "Timestamp Match:",
  newTime === rejected.updateTime
);

console.log("HTTP Status:", valid.status);

const validBody = await valid.text();

console.log("Response Body:", validBody);

assert.equal(valid.status, 200);

    console.log("PASS: Current Claim Accepted");
    passed++;

    // 7. Verify both fields updated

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
    // Remove only the isolated test document

    const cleanup = await fetch(DOC_URL, {
      method: "DELETE",
      headers,
    });

    console.log("Cleanup HTTP Status:", cleanup.status);
  }
}

main().catch((error) => {
  console.error("TEST FAILED:", error);
  process.exitCode = 1;
});