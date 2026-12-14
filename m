From: Gleb Pesin <dormancygrace@gmail.com>
Date: Mon, 14 Dec 2026 20:22:32 +0200
Subject: [PATCH] riscv: vector: Preserve VXRM and VXSAT across XTheadVector
 switches
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-riscv-xtheadvector-vcsr-v1-1-cdf8431d8c52@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ7CIBBFr9LMWqIg7cKrGBcwjIILMDMtIWl6d
 0GX7+W/v4MQJxK4TTsw1SSp5A76NAFGl1+kUugM5mIWbbRVnASramskFyrhWlhVFFbWXmdtbJj
 RL9DrD9Mztd/z/fFn2fy7F+NuLLwTUp5dxjgUlkDtPCQcxxdc4lS7mAAAAA==
X-Change-ID: 20261214-riscv-xtheadvector-vcsr-4435124d5cb6
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>
Cc: linux-riscv@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Andy Chiu <tchiu@tenstorrent.com>, 
 Charlie Jenkins <thecharlesjenkins@gmail.com>, stable@vger.kernel.org, 
 Gleb Pesin <dormancygrace@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797272553; l=6897;
 i=dormancygrace@gmail.com; s=20261006; h=from:subject:message-id;
 bh=Z1paUxEzQoqqK98RPZ9nd2/w1g/e0hc+ytFgjE3iz5U=;
 b=gIThXmFXUH0QrcVQnCHADwnH5vTCt6qqaFjRzWu6G4/0xLkWV6QuAC/evSC5mK1yX0Rafqvdb
 ujUPFuUMO+8CWzjIHEEHFUyeimzgZlAZlBf8a0EnFBhyvtDtvaqz1KS
X-Developer-Key: i=dormancygrace@gmail.com; a=ed25519;
 pk=Ha8pk6XE0bhPh/mNtu1MKWgYqiX+CxZdhLyDR1rgD/M=
X-Endpoint-Received: by B4 Relay for dormancygrace@gmail.com/20261006 with auth_id=1121
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the T-Head C906 in the SG2002, VXRM and VXSAT alias bits 10:9
and 8 of FCSR. Writing these CSRs can leave the vector state clean.
This breaks two assumptions in the context switch code.

First, switching the FPU restores the incoming FCSR before saving
the outgoing vector state. A vector save can therefore sample the
incoming task's rounding mode and saturation flag. Switch the vector
state first on XTheadVector systems.

Second, a task can change just these fields after a vector restore.
If VS stays clean, the save skips the vector state entirely. The
deferred vector restore then overwrites the correct FCSR fields with
the old values in thread.vstate.vcsr.

For example, prime the vector state with vsetvli, set VXRM to 1 and
VXSAT to 0, and let another task run on the same CPU. On resuming,
set VXRM to 2 and VXSAT to 1 and spin until preempted again. A
stopped task can have 5 in FCSR[10:8] but still have 2 in the vector
regset's vcsr. On return to userspace it reads back 2. A system call
in the spin loop can hide the problem by dirtying the vector state.

Refresh only the two shared fields for a clean XTheadVector context.
Enable FS and the T-Head vector unit for the reads and restore the
previous status afterwards. Leave VS=Initial alone as it can mean
that a deferred restore is pending and the hardware state does not
belong to this task.

Tested on a single-core SG2002 running Linux 7.3.8 with downstream
patches. Both kernels already switched the vector state first. With
only that ordering fix, all 128 CSR-only handoffs lost the new value.
Refreshing the shared fields reduced the failures to zero. A separate
test of vnclipu after preemption went from 176 incorrect results out
of 512 elements to none.

OpenAI Codex helped diagnose the failure, write the fix and this
changelog, and run the tests on the board.

Fixes: d863910eabaf ("riscv: vector: Support xtheadvector save/restore")
Cc: stable@vger.kernel.org
Signed-off-by: Gleb Pesin <dormancygrace@gmail.com>
---
Additional test details for the Sipeed NanoKVM PCIe (SG2002, C906,
VLEN 128). Two tasks on one CPU passed control through shared memory.
The task under test issued no system calls between writing the CSRs
and being preempted. The same GCC-built binaries ran on both kernels.

Failures on downstream Linux 7.3.8:

                                      Ordering only    Both fixes
CSR-only handoffs                         128/128          0/128
Stopped child, vector regset stale          64/64           0/64
Handoffs with vsetvli before CSR writes      0/128          0/128
Incorrect vnclipu output elements          176/512          0/512
Busy-loop runs with a CSR mismatch          50/50           0/50

Both kernels included the switch ordering change. This comparison
isolates the clean-state fix. The stopped-child test read the FP and
vector regsets without modifying either one.

I also built the affected objects on v7.4-rc7 with XTheadVector,
with standard V only, and with vector support disabled. Hardware
testing used the downstream kernels only.
---
 arch/riscv/include/asm/switch_to.h |  5 ++++-
 arch/riscv/include/asm/vector.h    | 46 +++++++++++++++++++++-----------------
 2 files changed, 29 insertions(+), 22 deletions(-)

diff --git a/arch/riscv/include/asm/switch_to.h b/arch/riscv/include/asm/switch_to.h
index 970f899..822dd19 100644
--- a/arch/riscv/include/asm/switch_to.h
+++ b/arch/riscv/include/asm/switch_to.h
@@ -134,9 +134,12 @@ do {							\
 	struct task_struct *__prev = (prev);		\
 	struct task_struct *__next = (next);		\
 	__set_prev_cpu(__prev->thread);			\
+	/* C906 FCSR aliases VXRM/VXSAT: save V before restoring next FCSR. */ \
+	if (has_xtheadvector())				\
+		__switch_to_vector(__prev, __next);	\
 	if (has_fpu())					\
 		__switch_to_fpu(__prev, __next);	\
-	if (has_vector() || has_xtheadvector())		\
+	if (has_vector() && !has_xtheadvector())		\
 		__switch_to_vector(__prev, __next);	\
 	if (has_srmcfg())				\
 		__switch_to_srmcfg(__next);		\
diff --git a/arch/riscv/include/asm/vector.h b/arch/riscv/include/asm/vector.h
index 3381a53..08268f8 100644
--- a/arch/riscv/include/asm/vector.h
+++ b/arch/riscv/include/asm/vector.h
@@ -131,6 +131,20 @@ static __always_inline bool riscv_v_is_on(void)
 	return !!(csr_read(CSR_SSTATUS) & SR_VS);
 }
 
+/*
+ * XTheadVector uses separate CSRs. The C906 requires FS for both.
+ * A clean vector context can also reach here with the vector unit off.
+ */
+static __always_inline unsigned long __xthead_vcsr_read(void)
+{
+	unsigned long status, vcsr;
+
+	status = csr_read_set(CSR_STATUS, SR_FS_DIRTY | SR_VS_THEAD);
+	vcsr = csr_read(CSR_VXSAT) | (csr_read(CSR_VXRM) << CSR_VXRM_SHIFT);
+	csr_write(CSR_STATUS, status);
+	return vcsr;
+}
+
 static __always_inline void __vstate_csr_save(struct __riscv_v_ext_state *dest)
 {
 	asm volatile (
@@ -141,28 +155,8 @@ static __always_inline void __vstate_csr_save(struct __riscv_v_ext_state *dest)
 		: :);
 
 	if (has_xtheadvector()) {
-		unsigned long status;
-
-		/*
-		 * CSR_VCSR is defined as
-		 * [2:1] - vxrm[1:0]
-		 * [0] - vxsat
-		 * The earlier vector spec implemented by T-Head uses separate
-		 * registers for the same bit-elements, so just combine those
-		 * into the existing output field.
-		 *
-		 * Additionally T-Head cores need FS to be enabled when accessing
-		 * the VXRM and VXSAT CSRs, otherwise ending in illegal instructions.
-		 * Though the cores do not implement the VXRM and VXSAT fields in the
-		 * FCSR CSR that vector-0.7.1 specifies.
-		 */
-		status = csr_read_set(CSR_STATUS, SR_FS_DIRTY);
-		dest->vcsr = csr_read(CSR_VXSAT) | csr_read(CSR_VXRM) << CSR_VXRM_SHIFT;
-
+		dest->vcsr = __xthead_vcsr_read();
 		dest->vlenb = riscv_v_vsize / 32;
-
-		if ((status & SR_FS) != SR_FS_DIRTY)
-			csr_write(CSR_STATUS, status);
 	} else {
 		dest->vcsr = csr_read(CSR_VCSR);
 		dest->vlenb = csr_read(CSR_VLENB);
@@ -314,6 +308,16 @@ static inline void riscv_v_vstate_save(struct __riscv_v_ext_state *vstate,
 	if (__riscv_v_vstate_check(regs->status, DIRTY)) {
 		__riscv_v_vstate_save(vstate, vstate->datap);
 		__riscv_v_vstate_clean(regs);
+	} else if (has_xtheadvector() &&
+		   __riscv_v_vstate_check(regs->status, CLEAN)) {
+		/*
+		 * C906 aliases VXRM/VXSAT in FCSR. Writing these CSRs can
+		 * leave VS clean, yet the deferred vector restore writes
+		 * them back after FCSR. Refresh only the shared fields.
+		 * INITIAL can mean a restore is pending, so hardware need
+		 * not belong to this task in that state.
+		 */
+		vstate->vcsr = __xthead_vcsr_read();
 	}
 }
 

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261214-riscv-xtheadvector-vcsr-4435124d5cb6

Best regards,
--  
Gleb Pesin <dormancygrace@gmail.com>

