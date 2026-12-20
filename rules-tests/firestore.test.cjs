
const fs = require("node:fs");
const path = require("node:path");

const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails
} = require("@firebase/rules-unit-testing");

const {
  doc,
  setDoc,
  updateDoc,
  serverTimestamp,
  Timestamp
} = require("firebase/firestore");

// Local emulator only
const PROJECT_ID = "demo-smart-farm";
const DEVICE_PATH = "pico01/devices";

const rules = fs.readFileSync(
  path.join(__dirname, "../firestore.rules"),
  "utf8"
);

// Read test identities from local security rules
function getUid(functionName) {
  const pattern = new RegExp(
    "function\\s+" + functionName +
    "\\s*\\(\\s*\\)\\s*\\{[^}]*?request\\.auth\\.uid\\s*==\\s*['\"]([^'\"]+)['\"]"
  );

  const match = rules.match(pattern);

  if (!match) {
    throw new Error("UID not found: " + functionName);
  }

  return match[1];
}

const OWNER_UID = getUid("isOwner");
const PICO_UID = getUid("isPico");

let testEnv;
let passed = 0;
let failed = 0;


// ========================================
// Test Database Initialization
// ========================================

async function seedDevice(overrides = {}) {
  await testEnv.withSecurityRulesDisabled(
    async (context) => {
      await setDoc(
        doc(context.firestore(), DEVICE_PATH),
        {
          manualPumpRequestId: "idle",
          manualPumpHandledId: "idle",
          manualPumpDuration: 5,
          manualPumpRequestedAt:
            Timestamp.fromMillis(0),

          manualStopRequestId: "idle",
          manualStopHandledId: "idle",
          manualStopTargetId: "idle",
          manualStopRequestedAt:
            Timestamp.fromMillis(0),

          pumpStatus: false,
          autoWatering: false,

          ...overrides
        }
      );
    }
  );
}


// ========================================
// Valid START Command
// ========================================

function validCommand(overrides = {}) {
  return {
    manualPumpRequestId: "test-command-001",
    manualPumpDuration: 5,
    manualPumpRequestedAt: serverTimestamp(),

    ...overrides
  };
}


// ========================================
// Valid STOP Command
// ========================================

function validStopCommand(overrides = {}) {
  return {
    manualStopRequestId: "stop-command-001",
    manualStopTargetId: "active-command-001",
    manualStopRequestedAt: serverTimestamp(),

    ...overrides
  };
}


// Active manual watering state
const activePump = {
  manualPumpRequestId: "active-command-001",
  manualPumpHandledId: "active-command-001",
  pumpStatus: true
};


// Pending STOP state
const pendingStop = {
  ...activePump,

  manualStopRequestId: "stop-command-001",
  manualStopHandledId: "idle",
  manualStopTargetId: "active-command-001"
};


// ========================================
// Test Runner
// ========================================

async function runTest(name, action, initial = {}) {
  try {
    await seedDevice(initial);
    await action();

    passed++;
    console.log("PASS:", name);

  } catch (error) {
    failed++;
    console.log("FAIL:", name);
    console.log("Reason:", error.message);
  }
}


// ========================================
// Main Test
// ========================================

async function main() {

  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,

    firestore: {
      host: "127.0.0.1",
      port: 8080,
      rules: rules
    }
  });

  const owner = doc(
    testEnv.authenticatedContext(OWNER_UID).firestore(),
    DEVICE_PATH
  );

  const pico = doc(
    testEnv.authenticatedContext(PICO_UID).firestore(),
    DEVICE_PATH
  );

  const stranger = doc(
    testEnv.authenticatedContext("unknown-user").firestore(),
    DEVICE_PATH
  );

  const guest = doc(
    testEnv.unauthenticatedContext().firestore(),
    DEVICE_PATH
  );

  console.log("==============================");
  console.log("Smart Farm Security Rules Test");
  console.log("Project:", PROJECT_ID);
  console.log("Environment: LOCAL EMULATOR");
  console.log("==============================");


  // ======================================
  // START Security Tests (01 - 13)
  // ======================================

  console.log("\n[START SECURITY TESTS]");

  // 01
  await runTest("Owner valid command", () =>
    assertSucceeds(updateDoc(owner, validCommand()))
  );

  // 02
  await runTest("Unauthenticated user denied", () =>
    assertFails(updateDoc(guest, validCommand()))
  );

  // 03
  await runTest("Unknown user denied", () =>
    assertFails(updateDoc(stranger, validCommand()))
  );

  // 04
  await runTest("Duration 0 denied", () =>
    assertFails(updateDoc(owner, validCommand({
      manualPumpDuration: 0
    })))
  );

  // 05
  await runTest("Duration 11 denied", () =>
    assertFails(updateDoc(owner, validCommand({
      manualPumpDuration: 11
    })))
  );

  // 06
  await runTest("Expired timestamp denied", () =>
    assertFails(updateDoc(owner, validCommand({
      manualPumpRequestedAt:
        Timestamp.fromMillis(Date.now() - 120000)
    })))
  );

  // 07
  await runTest("Future timestamp denied", () =>
    assertFails(updateDoc(owner, validCommand({
      manualPumpRequestedAt:
        Timestamp.fromMillis(Date.now() + 120000)
    })))
  );

  // 08
  await runTest("Invalid timestamp type denied", () =>
    assertFails(updateDoc(owner, validCommand({
      manualPumpRequestedAt: "invalid_timestamp"
    })))
  );

  // 09
  await runTest("Pump busy command denied", () =>
    assertFails(updateDoc(owner, validCommand())),
    {
      pumpStatus: true
    }
  );

  // 10
  await runTest("Pending command denied", () =>
    assertFails(updateDoc(owner, validCommand())),
    {
      manualPumpRequestId: "pending-command",
      manualPumpHandledId: "idle"
    }
  );

  // 11
  await runTest("Owner pump status update denied", () =>
    assertFails(updateDoc(owner, {
      pumpStatus: true
    }))
  );

  // 12
  await runTest("Pico acknowledgement allowed", () =>
    assertSucceeds(updateDoc(pico, {
      manualPumpHandledId: "pending-command"
    })),
    {
      manualPumpRequestId: "pending-command",
      manualPumpHandledId: "idle"
    }
  );

  // 13
await runTest("Pico standalone pump ON denied", () =>
  assertFails(updateDoc(pico, {
    pumpStatus: true
  }))
);


  // ======================================
  // STOP Security Tests (14 - 25)
  // ======================================

  console.log("\n[STOP SECURITY TESTS]");

  // 14
  await runTest("Owner STOP request allowed", () =>
    assertSucceeds(
      updateDoc(owner, validStopCommand())
    ),
    activePump
  );

  // 15
  await runTest("Unknown user STOP denied", () =>
    assertFails(
      updateDoc(stranger, validStopCommand())
    ),
    activePump
  );

  // 16
  await runTest("Unauthenticated STOP denied", () =>
    assertFails(
      updateDoc(guest, validStopCommand())
    ),
    activePump
  );

  // 17
  await runTest("Pico STOP request denied", () =>
    assertFails(
      updateDoc(pico, validStopCommand())
    ),
    activePump
  );

  // 18
  await runTest("Empty STOP ID denied", () =>
    assertFails(
      updateDoc(owner, validStopCommand({
        manualStopRequestId: ""
      }))
    ),
    activePump
  );

  // 19
  await runTest("Duplicate STOP ID denied", () =>
    assertFails(
      updateDoc(owner, validStopCommand())
    ),
    pendingStop
  );

  // 20
  await runTest("Wrong STOP target denied", () =>
    assertFails(
      updateDoc(owner, validStopCommand({
        manualStopTargetId: "wrong-command-999"
      }))
    ),
    activePump
  );

  // 21
  await runTest("Expired STOP timestamp denied", () =>
    assertFails(
      updateDoc(owner, validStopCommand({
        manualStopRequestedAt:
          Timestamp.fromMillis(Date.now() - 120000)
      }))
    ),
    activePump
  );

  // 22
  await runTest("Future STOP timestamp denied", () =>
    assertFails(
      updateDoc(owner, validStopCommand({
        manualStopRequestedAt:
          Timestamp.fromMillis(Date.now() + 120000)
      }))
    ),
    activePump
  );

  // 23
  await runTest("Owner STOP acknowledgement denied", () =>
    assertFails(
      updateDoc(owner, {
        manualStopHandledId: "stop-command-001"
      })
    ),
    pendingStop
  );

  // 24
  await runTest("Pico STOP acknowledgement allowed", () =>
    assertSucceeds(
      updateDoc(pico, {
        manualStopHandledId: "stop-command-001"
      })
    ),
    pendingStop
  );

  // 25
  await runTest("Wrong STOP acknowledgement denied", () =>
    assertFails(
      updateDoc(pico, {
        manualStopHandledId: "wrong-stop-id"
      })
    ),
    pendingStop
  );

  // ======================================
// Additional STOP Security Tests
// ======================================

console.log("\n[ADDITIONAL STOP SECURITY TESTS]");

// 26
await runTest("Pending START STOP allowed", () =>
  assertSucceeds(
    updateDoc(owner, validStopCommand())
  ),
  {
    manualPumpRequestId: "active-command-001",
    manualPumpHandledId: "idle",
    pumpStatus: false
  }
);

// 27
await runTest("Oversized STOP ID denied", () =>
  assertFails(
    updateDoc(owner, validStopCommand({
      manualStopRequestId: "x".repeat(129)
    }))
  ),
  activePump
);

// 28
await runTest("Invalid STOP timestamp denied", () =>
  assertFails(
    updateDoc(owner, validStopCommand({
      manualStopRequestedAt: "invalid_timestamp"
    }))
  ),
  activePump
);

// 29
await runTest("Idle STOP ID denied", () =>
  assertFails(
    updateDoc(owner, validStopCommand({
      manualStopRequestId: "idle"
    }))
  ),
  {
    ...activePump,
    manualStopRequestId: "previous-stop"
  }
);

// 30
await runTest("STOP with sensor update denied", () =>
  assertFails(
    updateDoc(owner, validStopCommand({
      temperature: 99
    }))
  ),
  activePump
);

// 31
await runTest("STOP without START denied", () =>
  assertFails(
    updateDoc(owner, validStopCommand({
      manualStopTargetId: "idle"
    }))
  )
);

// ======================================
// Atomic START Claim Tests (32 - 44)
// ======================================

console.log("\n[ATOMIC START CLAIM TESTS]");

const atomicPending = {
  manualPumpRequestId: "atomic-start-001",
  manualPumpHandledId: "idle",
  manualPumpDuration: 5,
  manualPumpRequestedAt: Timestamp.now(),
  pumpStatus: false
};

function atomicClaim(overrides = {}) {
  return {
    manualPumpHandledId: "atomic-start-001",
    pumpStatus: true,
    ...overrides
  };
}

// 32
await runTest("Pico valid atomic START allowed", () =>
  assertSucceeds(
    updateDoc(pico, atomicClaim())
  ),
  atomicPending
);

// 33
await runTest("Owner atomic START denied", () =>
  assertFails(
    updateDoc(owner, atomicClaim())
  ),
  atomicPending
);

// 34
await runTest("Unknown atomic START denied", () =>
  assertFails(
    updateDoc(stranger, atomicClaim())
  ),
  atomicPending
);

// 35
await runTest("Wrong atomic START ID denied", () =>
  assertFails(
    updateDoc(pico, atomicClaim({
      manualPumpHandledId: "wrong-id"
    }))
  ),
  atomicPending
);

// 36
await runTest("Already handled START denied", () =>
  assertFails(
    updateDoc(pico, atomicClaim())
  ),
  {
    ...atomicPending,
    manualPumpHandledId: "atomic-start-001"
  }
);

// 37
await runTest("Busy atomic START denied", () =>
  assertFails(
    updateDoc(pico, atomicClaim())
  ),
  {
    ...atomicPending,
    pumpStatus: true
  }
);

// 38
await runTest("Expired atomic START denied", () =>
  assertFails(
    updateDoc(pico, atomicClaim())
  ),
  {
    ...atomicPending,
    manualPumpRequestedAt:
      Timestamp.fromMillis(Date.now() - 120000)
  }
);

// 39
await runTest("Future atomic START denied", () =>
  assertFails(
    updateDoc(pico, atomicClaim())
  ),
  {
    ...atomicPending,
    manualPumpRequestedAt:
      Timestamp.fromMillis(Date.now() + 120000)
  }
);

// 40
await runTest("Matching pending STOP blocks START", () =>
  assertFails(
    updateDoc(pico, atomicClaim())
  ),
  {
    ...atomicPending,
    manualStopRequestId: "atomic-stop-001",
    manualStopHandledId: "idle",
    manualStopTargetId: "atomic-start-001"
  }
);

// 41
await runTest("Handled STOP allows atomic START", () =>
  assertSucceeds(
    updateDoc(pico, atomicClaim())
  ),
  {
    ...atomicPending,
    manualStopRequestId: "atomic-stop-001",
    manualStopHandledId: "atomic-stop-001",
    manualStopTargetId: "atomic-start-001"
  }
);

// 42
await runTest("Unrelated STOP allows atomic START", () =>
  assertSucceeds(
    updateDoc(pico, atomicClaim())
  ),
  {
    ...atomicPending,
    manualStopRequestId: "atomic-stop-002",
    manualStopHandledId: "idle",
    manualStopTargetId: "another-start-id"
  }
);

// 43
await runTest("Invalid atomic duration denied", () =>
  assertFails(
    updateDoc(pico, atomicClaim())
  ),
  {
    ...atomicPending,
    manualPumpDuration: 11
  }
);

// 44
await runTest("Atomic START with sensor update denied", () =>
  assertFails(
    updateDoc(pico, atomicClaim({
      temperature: 99
    }))
  ),
  atomicPending
);

// 45
await runTest("Pico pump OFF allowed", () =>
  assertSucceeds(updateDoc(pico, {
    pumpStatus: false
  })),
  {
    ...atomicPending,
    manualPumpHandledId: "atomic-start-001",
    pumpStatus: true
  }
);

  // ======================================
  // Final Result
  // ======================================

  console.log("\n==============================");
  console.log("SECURITY TEST RESULT");
  console.log("==============================");
  console.log("Passed:", passed);
  console.log("Failed:", failed);
  console.log("Total:", passed + failed);

  const total = passed + failed;

  const successRate = total > 0
    ? ((passed / total) * 100).toFixed(1)
    : "0.0";

  console.log("Success Rate:", successRate + "%");

  if (failed === 0 && passed === 45) {
    console.log("ALL SECURITY TESTS PASSED!");
  } else {
    console.log("SECURITY TESTS FAILED!");
    process.exitCode = 1;
  }

  console.log("==============================");
}


main()
  .catch((error) => {
    console.error("Test System Error:", error);
    process.exitCode = 1;
  })
  .finally(async () => {
    if (testEnv) {
      await testEnv.cleanup();
    }
  });
