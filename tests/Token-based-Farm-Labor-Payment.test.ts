import { describe, expect, it, beforeEach } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const address1 = accounts.get("wallet_1")!;
const address2 = accounts.get("wallet_2")!;
const address3 = accounts.get("wallet_3")!;

const contractName = "Token-based-Farm-Labor-Payment";

describe("Token-based Farm Labor Payment Tests", () => {
  beforeEach(() => {
    simnet.mineEmptyBlocks(1);
  });

  describe("Basic Contract Setup", () => {
    it("ensures simnet is well initialized", () => {
      expect(simnet.blockHeight).toBeDefined();
    });

    it("can register a farm", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "register-farm",
        [Cl.stringAscii("Test Farm"), Cl.stringAscii("Test Location")],
        address1
      );
      expect(result).toBeOk(Cl.uint(1));
    });

    it("can register a worker", () => {
      // First register a farm
      simnet.callPublicFn(
        contractName,
        "register-farm",
        [Cl.stringAscii("Test Farm"), Cl.stringAscii("Test Location")],
        address1
      );
      
      // Then register worker
      const { result } = simnet.callPublicFn(
        contractName,
        "register-worker",
        [Cl.stringAscii("Test Worker"), Cl.uint(1), Cl.uint(1000)],
        address2
      );
      expect(result).toBeOk(Cl.bool(true));
    });
  });

  describe("Worker Bonus System - Core Functions", () => {
    beforeEach(() => {
      // Setup: Register farm and worker
      simnet.callPublicFn(
        contractName,
        "register-farm",
        [Cl.stringAscii("Bonus Test Farm"), Cl.stringAscii("Farm Location")],
        address1
      );
      simnet.callPublicFn(
        contractName,
        "register-worker",
        [Cl.stringAscii("Test Worker"), Cl.uint(1), Cl.uint(1000)],
        address2
      );
    });

    it("allows farm owner to allocate bonus pool", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "allocate-bonus-pool",
        [Cl.uint(1), Cl.uint(50000)],
        address1
      );
      expect(result).toBeOk(Cl.bool(true));
    });

    it("prevents unauthorized bonus pool allocation", () => {
      const { result } = simnet.callPublicFn(
        contractName,
        "allocate-bonus-pool",
        [Cl.uint(1), Cl.uint(50000)],
        address2 // worker trying to allocate
      );
      expect(result).toBeErr(Cl.uint(100)); // ERR_UNAUTHORIZED
    });

    it("creates different bonus types successfully", () => {
      // Allocate pool first
      simnet.callPublicFn(
        contractName,
        "allocate-bonus-pool",
        [Cl.uint(1), Cl.uint(100000)],
        address1
      );

      // Test milestone bonus
      const milestone = simnet.callPublicFn(
        contractName,
        "create-bonus-type",
        [
          Cl.uint(1), Cl.uint(0), Cl.stringAscii("Milestone"),
          Cl.stringAscii("500 hour milestone"), Cl.uint(5000),
          Cl.uint(500), Cl.uint(1008)
        ],
        address1
      );
      expect(milestone.result).toBeOk(Cl.uint(1));

      // Test custom bonus
      const custom = simnet.callPublicFn(
        contractName,
        "create-bonus-type",
        [
          Cl.uint(1), Cl.uint(3), Cl.stringAscii("Custom"),
          Cl.stringAscii("Special award"), Cl.uint(7500),
          Cl.uint(0), Cl.uint(504)
        ],
        address1
      );
      expect(custom.result).toBeOk(Cl.uint(2));
    });

    it("checks bonus eligibility correctly", () => {
      // Setup
      simnet.callPublicFn(contractName, "allocate-bonus-pool", [Cl.uint(1), Cl.uint(50000)], address1);
      simnet.callPublicFn(contractName, "create-bonus-type", [
        Cl.uint(1), Cl.uint(2), Cl.stringAscii("Performance"),
        Cl.stringAscii("High performance bonus"), Cl.uint(5000),
        Cl.uint(70), Cl.uint(1008)
      ], address1);

      const { result } = simnet.callPublicFn(
        contractName,
        "check-bonus-eligibility",
        [Cl.principal(address2), Cl.uint(1)],
        address1
      );
      // Worker starts with performance score 50, threshold is 70
      expect(result).toBeOk(Cl.bool(false));
    });

    it("awards bonus successfully when eligible", () => {
      // Setup with custom bonus (always eligible)
      simnet.callPublicFn(contractName, "allocate-bonus-pool", [Cl.uint(1), Cl.uint(50000)], address1);
      simnet.callPublicFn(contractName, "create-bonus-type", [
        Cl.uint(1), Cl.uint(3), Cl.stringAscii("Custom"),
        Cl.stringAscii("Special bonus"), Cl.uint(5000),
        Cl.uint(0), Cl.uint(100)
      ], address1);
      simnet.callPublicFn(contractName, "check-bonus-eligibility", [Cl.principal(address2), Cl.uint(1)], address1);

      const { result } = simnet.callPublicFn(
        contractName,
        "award-bonus",
        [Cl.principal(address2), Cl.uint(1)],
        address1
      );
      expect(result).toBeOk(Cl.uint(1)); // bonus-id
    });

    it("validates authorization properly", () => {
      simnet.callPublicFn(contractName, "allocate-bonus-pool", [Cl.uint(1), Cl.uint(50000)], address1);
      simnet.callPublicFn(contractName, "create-bonus-type", [
        Cl.uint(1), Cl.uint(0), Cl.stringAscii("Test"),
        Cl.stringAscii("Test bonus"), Cl.uint(5000),
        Cl.uint(100), Cl.uint(1008)
      ], address1);

      // Worker trying to create bonus type
      const unauthorized = simnet.callPublicFn(
        contractName,
        "create-bonus-type",
        [
          Cl.uint(1), Cl.uint(0), Cl.stringAscii("Unauthorized"),
          Cl.stringAscii("Should fail"), Cl.uint(5000),
          Cl.uint(100), Cl.uint(1008)
        ],
        address2
      );
      expect(unauthorized.result).toBeErr(Cl.uint(100)); // ERR_UNAUTHORIZED
    });
  });
});
