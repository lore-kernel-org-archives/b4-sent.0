From: Xuheng Li <xuheng@cs.columbia.edu>
Date: Sun, 06 Dec 2026 21:06:31 +0000
Subject: [PATCH v3] KVM: arm64: pkvm: Roll back only the caller's own
 CPU_ON
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-pkvm-cpu-on-rollback-v3-1-daf60b8f7dab@cs.columbia.edu>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XOSw6CMBCA4auQrh1CH9DKynsYF6Ut0vAoaaXRE
 O5uYWVijMt/kvlmVhSMtyagOluRN9EG66YU9JQh1cnpbsDq1IgUpMKkYDD3cQQ1L+Am8G4YGql
 6oExQwyqqWctRWp29ae3zYK+31J0ND+dfx5WI9+kfMGLAcC6FlqVqOKX8okKu3LCMjZW50Qva2
 Ug+qeoHRRKVHmu5IEpiQb+pbdveNXRjRQkBAAA=
X-Change-ID: 20261204-pkvm-cpu-on-rollback-3483e463d4f7
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>
Cc: linux-arm-kernel@lists.infradead.org, kvmarm@lists.linux.dev, 
 Xuheng Li <xuheng@cs.columbia.edu>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796591201; l=13014;
 i=xuheng@cs.columbia.edu; s=20261028; h=from:subject:message-id;
 bh=zjJG1tDKzjk1VUbZu0+wOnZ/B+T/gJN1PJhCDdSl2ek=;
 b=DHAGxXhFfF/rmvdDtlFHG0zCMUNDhsJsZkeSNKHkcS72Ms4ZXfLF0O9Nv8sFXXHWVW7QZF33C
 XppuQzQOPhbCOsryhJKCfMye6gL78+5nb+ThmJvFJda91M4Tr+yX5Fz
X-Developer-Key: i=xuheng@cs.columbia.edu; a=ed25519;
 pk=L1HVV+goqxYmEMO/OXakL6uf9isSpgk2QrLlFqyZ2Qs=
X-Endpoint-Received: by B4 Relay for xuheng@cs.columbia.edu/20261028 with auth_id=1349
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a protected vCPU issues PSCI CPU_ON, pvm_psci_vcpu_on() marks the
target vCPU ON_PENDING and exits to the host, which then runs the
target. If the host reports that the call failed, pKVM undoes this
when it next enters the caller, by moving the target from ON_PENDING
back to OFF in handle_pvm_entry_hvc64().

This rollback does not check which CPU_ON made the target ON_PENDING.
For example, vCPU 0 issues CPU_ON for vCPU 2. The host fails the call
but runs vCPU 2 anyway, before resuming vCPU 0. vCPU 2 then turns
itself off with CPU_OFF, and vCPU 1 issues CPU_ON for it, so vCPU 2 is
ON_PENDING again. When the host resumes vCPU 0 before running vCPU 2
again, the rollback moves vCPU 2 to OFF. vCPU 1 is told that its
CPU_ON succeeded, but vCPU 2 stays OFF and never starts at vCPU 1's
entry point.

Fix this by recording in power_state which vCPU made the target
ON_PENDING, and only rolling back if it is the same vCPU. Replace
reset_state.reset with a PUBLISHED flag in power_state, so that the
caller, the flag and the power level always change together in a
single cmpxchg.

The caller is stored as vcpu_idx + 1, so __pkvm_init_vm() now rejects
VMs with more than KVM_MAX_VCPUS vCPUs to make sure it fits.

Fixes: 872383bd12e1 ("KVM: arm64: Add per-EC entry/exit state marshalling for protected guests")
Reviewed-by: Fuad Tabba <fuad.tabba@linux.dev>
Tested-by: Fuad Tabba <fuad.tabba@linux.dev>
Signed-off-by: Xuheng Li <xuheng@cs.columbia.edu>
---
Reproduced in QEMU with a three-vCPU protected guest and a test-only
host change that fails a CPU_ON after waking its target. Without this
patch, the target of the second CPU_ON never starts. With it, the
target starts at the second caller's entry point.

The patch was drafted with an AI assistant (Claude) and reviewed by me.
---
Changes in v3:
- Rewrite the commit message and shorten the comments (Marc).
- Link to v2: https://lore.kernel.org/r/20261206-pkvm-cpu-on-rollback-v2-1-d4ff782ca183@cs.columbia.edu

Changes in v2:
- Put the first-run power_state assignment on one line (Fuad).
- Collect Fuad's Reviewed-by and Tested-by.
- Link to v1: https://lore.kernel.org/r/20261204-pkvm-cpu-on-rollback-v1-1-958da5cb7337@cs.columbia.edu
---
 arch/arm64/kvm/hyp/include/nvhe/pkvm.h | 28 +++++++++++++--
 arch/arm64/kvm/hyp/nvhe/hyp-main.c     | 32 ++++++++---------
 arch/arm64/kvm/hyp/nvhe/pkvm.c         | 66 +++++++++++++++++-----------------
 3 files changed, 74 insertions(+), 52 deletions(-)

diff --git a/arch/arm64/kvm/hyp/include/nvhe/pkvm.h b/arch/arm64/kvm/hyp/include/nvhe/pkvm.h
index 0261b2bc681f..1874650ab79c 100644
--- a/arch/arm64/kvm/hyp/include/nvhe/pkvm.h
+++ b/arch/arm64/kvm/hyp/include/nvhe/pkvm.h
@@ -10,6 +10,8 @@
 #include <asm/kvm_hcall.h>
 #include <asm/kvm_pkvm.h>
 
+#include <uapi/linux/psci.h>
+
 #include <nvhe/gfp.h>
 #include <nvhe/spinlock.h>
 
@@ -42,12 +44,34 @@ struct pkvm_hyp_vcpu {
 	u32 exit_code;
 
 	/*
-	 * PSCI_0_2_AFFINITY_LEVEL_{OFF, ON_PENDING, ON}. A non-protected
-	 * vCPU is always ON.
+	 * PSCI_0_2_AFFINITY_LEVEL_{OFF, ON_PENDING, ON}, read with
+	 * pkvm_power_level(). A non-protected vCPU is always ON. While
+	 * ON_PENDING, the upper bits hold the vCPU that issued the CPU_ON
+	 * (vcpu_idx + 1, or 0 for the first run), and PKVM_POWER_PUBLISHED
+	 * is set once reset_state has been written.
 	 */
 	int power_state;
 };
 
+#define PKVM_POWER_LEVEL_MASK		0x7f
+#define PKVM_POWER_PUBLISHED		0x80
+#define PKVM_POWER_CALLER_SHIFT		8
+
+static inline int pkvm_power_level(int power_state)
+{
+	return power_state & PKVM_POWER_LEVEL_MASK;
+}
+
+/* The ON_PENDING value for a CPU_ON issued by @caller. */
+static inline int pkvm_power_pending(struct pkvm_hyp_vcpu *caller)
+{
+	/* __pkvm_init_vm() keeps vcpu_idx below KVM_MAX_VCPUS. */
+	BUILD_BUG_ON(KVM_MAX_VCPUS + 1 > (INT_MAX >> PKVM_POWER_CALLER_SHIFT));
+
+	return PSCI_0_2_AFFINITY_LEVEL_ON_PENDING |
+	       ((caller->vcpu.vcpu_idx + 1) << PKVM_POWER_CALLER_SHIFT);
+}
+
 /*
  * Holds the relevant data for running a vm in protected mode.
  */
diff --git a/arch/arm64/kvm/hyp/nvhe/hyp-main.c b/arch/arm64/kvm/hyp/nvhe/hyp-main.c
index 0c023ee0cf42..4e7dc707fcd0 100644
--- a/arch/arm64/kvm/hyp/nvhe/hyp-main.c
+++ b/arch/arm64/kvm/hyp/nvhe/hyp-main.c
@@ -282,7 +282,7 @@ static void handle_pvm_entry_hvc64(struct pkvm_hyp_vcpu *hyp_vcpu)
 			unsigned long cpu_id = smccc_get_arg1(vcpu);
 			struct pkvm_hyp_vcpu *target_vcpu;
 			struct pkvm_hyp_vm *hyp_vm;
-			int prev;
+			int mine, prev;
 
 			hyp_vm = pkvm_hyp_vcpu_to_hyp_vm(hyp_vcpu);
 			target_vcpu = pkvm_mpidr_to_hyp_vcpu(hyp_vm, cpu_id);
@@ -292,29 +292,25 @@ static void handle_pvm_entry_hvc64(struct pkvm_hyp_vcpu *hyp_vcpu)
 			 * entries are never removed, so the lookup cannot miss.
 			 * The release orders this vCPU's reset_state writes
 			 * before OFF, for the next CPU_ON.
+			 *
+			 * Only roll back our own CPU_ON: the target may have
+			 * run and powered off since, and another vCPU may have
+			 * issued a new CPU_ON for it.
 			 */
-			prev = cmpxchg_release(&target_vcpu->power_state,
-					       PSCI_0_2_AFFINITY_LEVEL_ON_PENDING,
+			mine = pkvm_power_pending(hyp_vcpu) | PKVM_POWER_PUBLISHED;
+			prev = cmpxchg_release(&target_vcpu->power_state, mine,
 					       PSCI_0_2_AFFINITY_LEVEL_OFF);
-			switch (prev) {
-			case PSCI_0_2_AFFINITY_LEVEL_ON_PENDING:
+			if (prev == mine) {
 				/*
-				 * Leave reset_state.reset set: a clear races a
-				 * fresh CPU_ON's publish. The stale pc/r0/be are
-				 * the guest's own. ALREADY_ON is PSCI's retry
-				 * signal for a CPU_ON that raced the CPU_OFF.
+				 * The target never ran our CPU_ON. ALREADY_ON
+				 * is PSCI's retry signal for a CPU_ON that raced
+				 * the CPU_OFF.
 				 */
 				if (ret != PSCI_RET_ALREADY_ON)
 					ret = PSCI_RET_INTERNAL_FAILURE;
-				break;
-			case PSCI_0_2_AFFINITY_LEVEL_ON:
-			case PSCI_0_2_AFFINITY_LEVEL_OFF:
-				/* Target already ran (and may have stopped). */
+			} else {
+				/* The target already ran our CPU_ON. */
 				ret = PSCI_RET_SUCCESS;
-				break;
-			default:
-				ret = PSCI_RET_INTERNAL_FAILURE;
-				break;
 			}
 		}
 
@@ -940,7 +936,7 @@ DEFINE_KVM_HOST_HCALL(int, __kvm_vcpu_run, struct kvm_vcpu __kern *, vcpu)
 		 * READ_ONCE suffices. ON_PENDING takes the reset; -ECANCELED
 		 * is a rollback that raced it.
 		 */
-		switch (READ_ONCE(hyp_vcpu->power_state)) {
+		switch (pkvm_power_level(READ_ONCE(hyp_vcpu->power_state))) {
 		case PSCI_0_2_AFFINITY_LEVEL_ON:
 			break;
 		case PSCI_0_2_AFFINITY_LEVEL_ON_PENDING:
diff --git a/arch/arm64/kvm/hyp/nvhe/pkvm.c b/arch/arm64/kvm/hyp/nvhe/pkvm.c
index 6442200cd40b..d4d3b3d8646c 100644
--- a/arch/arm64/kvm/hyp/nvhe/pkvm.c
+++ b/arch/arm64/kvm/hyp/nvhe/pkvm.c
@@ -466,7 +466,6 @@ static int pkvm_vcpu_init_psci(struct pkvm_hyp_vcpu *hyp_vcpu, u32 mp_state)
 		return -EINVAL;
 
 	if (mp_state == KVM_MP_STATE_STOPPED) {
-		reset_state->reset = false;
 		hyp_vcpu->power_state = PSCI_0_2_AFFINITY_LEVEL_OFF;
 		return 0;
 	}
@@ -479,8 +478,8 @@ static int pkvm_vcpu_init_psci(struct pkvm_hyp_vcpu *hyp_vcpu, u32 mp_state)
 	host_vcpu = hyp_vcpu->host_vcpu;
 	reset_state->pc = READ_ONCE(*vcpu_pc(host_vcpu));
 	reset_state->r0 = READ_ONCE(vcpu_gp_regs(host_vcpu)[0]);
-	reset_state->reset = true;
-	hyp_vcpu->power_state = PSCI_0_2_AFFINITY_LEVEL_ON_PENDING;
+	/* The first run has no caller that could roll it back. */
+	hyp_vcpu->power_state = PSCI_0_2_AFFINITY_LEVEL_ON_PENDING | PKVM_POWER_PUBLISHED;
 	return 0;
 }
 
@@ -929,7 +928,7 @@ int __pkvm_init_vm(struct kvm *host_kvm, void __kern *pgd_hva)
 		return ret;
 
 	nr_vcpus = READ_ONCE(host_kvm->created_vcpus);
-	if (nr_vcpus < 1) {
+	if (nr_vcpus < 1 || nr_vcpus > KVM_MAX_VCPUS) {
 		ret = -EINVAL;
 		goto err_unpin_kvm;
 	}
@@ -1225,40 +1224,45 @@ static void pkvm_memunshare_call(u64 *ret, struct kvm_vcpu *vcpu)
  * target's own CPU. Returns -ECANCELED, with no side effects, if a rollback
  * raced the reset.
  *
- * The requestor's PSCI CPU_ON, in pvm_psci_vcpu_on():
+ * The requestor's PSCI CPU_ON, in pvm_psci_vcpu_on(), where P names the
+ * requestor (pkvm_power_pending()):
  *
- *	cmpxchg_relaxed(power_state): OFF -> ON_PENDING
+ *	cmpxchg_relaxed(power_state): OFF -> P
  *	<ctrl>
  *	write_reset_state();
- *	smp_store_release(reset_state->reset, true);
+ *	smp_store_release(power_state, P | PUBLISHED);
  *
  * The target coming online here, running, then its PSCI CPU_OFF in
  * pvm_psci_vcpu_off():
  *
- *	smp_load_acquire(reset_state->reset) == true;
- *	cmpxchg_relaxed(power_state): ON_PENDING -> ON;
+ *	p = READ_ONCE(power_state), a published ON_PENDING;
+ *	cmpxchg_acquire(power_state): p -> ON;
  *	read_reset_state();
  *
  *	<run guest>
  *
- *	WRITE_ONCE(reset_state->reset, false);
  *	smp_store_release(power_state, OFF);
+ *
+ * A failed CPU_ON is rolled back in handle_pvm_entry_hvc64(), only from
+ * its own P | PUBLISHED.
  */
 int pkvm_reset_vcpu(struct pkvm_hyp_vcpu *hyp_vcpu)
 {
 	struct vcpu_reset_state *reset_state = &hyp_vcpu->vcpu.arch.reset_state;
+	int pending;
 
-	/*
-	 * Pairs with smp_store_release(&reset_state->reset, true) in
-	 * pvm_psci_vcpu_on(). The acquire must precede the cmpxchg: reversed, a
-	 * winning cmpxchg with a false acquire would leave power_state == ON
-	 * with the reset skipped.
-	 */
-	if (!smp_load_acquire(&reset_state->reset))
+	/* Only reset once the CPU_ON has written reset_state. */
+	pending = READ_ONCE(hyp_vcpu->power_state);
+	if (pkvm_power_level(pending) != PSCI_0_2_AFFINITY_LEVEL_ON_PENDING ||
+	    !(pending & PKVM_POWER_PUBLISHED))
 		return -ECANCELED;
 
-	if (cmpxchg_relaxed(&hyp_vcpu->power_state, PSCI_0_2_AFFINITY_LEVEL_ON_PENDING,
-			    PSCI_0_2_AFFINITY_LEVEL_ON) != PSCI_0_2_AFFINITY_LEVEL_ON_PENDING)
+	/*
+	 * Pairs with the smp_store_release() in pvm_psci_vcpu_on(). Fails if
+	 * a rollback raced with us.
+	 */
+	if (cmpxchg_acquire(&hyp_vcpu->power_state, pending,
+			    PSCI_0_2_AFFINITY_LEVEL_ON) != pending)
 		return -ECANCELED;
 
 	kvm_reset_vcpu_core(&hyp_vcpu->vcpu);
@@ -1302,7 +1306,7 @@ static bool pvm_psci_vcpu_on(struct pkvm_hyp_vcpu *hyp_vcpu)
 	struct vcpu_reset_state *reset_state;
 	struct pkvm_hyp_vcpu *target;
 	unsigned long cpu_id, ret;
-	int power_state;
+	int pending, power_state;
 
 	cpu_id = smccc_get_arg1(&hyp_vcpu->vcpu);
 	if (!kvm_psci_valid_affinity(&hyp_vcpu->vcpu, cpu_id)) {
@@ -1320,12 +1324,13 @@ static bool pvm_psci_vcpu_on(struct pkvm_hyp_vcpu *hyp_vcpu)
 	 * vCPUs race to power on the same target. The writes below depend on
 	 * the cmpxchg reading OFF, and that control dependency with the release
 	 * of OFF in pvm_psci_vcpu_off() orders them after the target's accesses
-	 * to reset_state, so relaxed suffices.
+	 * to reset_state, so relaxed suffices. The pending value records
+	 * this vCPU as the caller.
 	 */
+	pending = pkvm_power_pending(hyp_vcpu);
 	power_state = cmpxchg_relaxed(&target->power_state,
-				      PSCI_0_2_AFFINITY_LEVEL_OFF,
-				      PSCI_0_2_AFFINITY_LEVEL_ON_PENDING);
-	switch (power_state) {
+				      PSCI_0_2_AFFINITY_LEVEL_OFF, pending);
+	switch (pkvm_power_level(power_state)) {
 	case PSCI_0_2_AFFINITY_LEVEL_ON_PENDING:
 		ret = PSCI_RET_ON_PENDING;
 		goto error;
@@ -1344,10 +1349,10 @@ static bool pvm_psci_vcpu_on(struct pkvm_hyp_vcpu *hyp_vcpu)
 	WRITE_ONCE(reset_state->r0, smccc_get_arg3(&hyp_vcpu->vcpu));
 	WRITE_ONCE(reset_state->be, kvm_vcpu_is_be(&hyp_vcpu->vcpu));
 	/*
-	 * Publish reset_state.{pc, r0, be} to the target vCPU. Pairs with
-	 * smp_load_acquire(&reset_state->reset) in pkvm_reset_vcpu().
+	 * Publish reset_state.{pc, r0, be} to the target vCPU. Pairs with the
+	 * cmpxchg_acquire() in pkvm_reset_vcpu().
 	 */
-	smp_store_release(&reset_state->reset, true);
+	smp_store_release(&target->power_state, pending | PKVM_POWER_PUBLISHED);
 
 	/* The host requests KVM_REQ_VCPU_RESET and wakes the target. */
 	return false;
@@ -1366,12 +1371,9 @@ static bool pvm_psci_vcpu_off(struct pkvm_hyp_vcpu *hyp_vcpu)
 	/* No other writer runs while this vCPU is ON and executing. */
 	WARN_ON(READ_ONCE(hyp_vcpu->power_state) != PSCI_0_2_AFFINITY_LEVEL_ON);
 
-	WRITE_ONCE(hyp_vcpu->vcpu.arch.reset_state.reset, false);
-
 	/*
-	 * Orders pkvm_reset_vcpu()'s accesses to reset_state, and the clear
-	 * above, before OFF. Pairs with the control dependency in
-	 * pvm_psci_vcpu_on().
+	 * Orders pkvm_reset_vcpu()'s accesses to reset_state before OFF.
+	 * Pairs with the control dependency in pvm_psci_vcpu_on().
 	 */
 	smp_store_release(&hyp_vcpu->power_state, PSCI_0_2_AFFINITY_LEVEL_OFF);
 

---
base-commit: 007722b8211f7b34fdf21b1e6a9c32497633ea29
change-id: 20261204-pkvm-cpu-on-rollback-3483e463d4f7

Best regards,
-- 
Xuheng Li <xuheng@cs.columbia.edu>

