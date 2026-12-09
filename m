From: Minhang Zhang <sesame_h@qq.com>
Date: Wed, 09 Dec 2026 14:10:17 +0800
Subject: [PATCH v3 2/3] KVM: arm64: Save/Restore guest DISR_EL1 whenever
 the host has RAS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-kvmarm-resend-v2-20261208-v3-2-ff55f7fc1709@qq.com>
References: <20261209-kvmarm-resend-v2-20261208-v3-0-ff55f7fc1709@qq.com>
In-Reply-To: <20261209-kvmarm-resend-v2-20261208-v3-0-ff55f7fc1709@qq.com>
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>
Cc: Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, James Morse <james.morse@arm.com>, 
 Ben Horgan <ben.horgan@arm.com>, linux-arm-kernel@lists.infradead.org, 
 kvmarm@lists.linux.dev, Minhang Zhang <zhangminhang@kylinos.cn>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796796622; l=4950;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=h20+bJJcBhZPFFWPL2JM8Qf/cNFOGxrZ26R7vc5XVyc=;
 b=+GUvvhoxUafIGP+MS6oLiLfO416muU/ab19xrcGLDctZTcTnncukHAUdGKueOYmrhykbQsa5h
 26rPjZke8CtAzqH47w6E9EcOGRlmAs5/dT6qbSxHfebHLEFdB1cJ/Nt
X-Developer-Key: i=sesame_h@qq.com; a=ed25519;
 pk=3LJtvnpnyAoAfSPUlwnVpl5KvsgRTVX/LO+lD7i9MMU=
X-Endpoint-Received: by B4 Relay for sesame_h@qq.com/20261208-kvmarm-qq with auth_id=1795
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Minhang Zhang <zhangminhang@kylinos.cn>

__sysreg_save_el2_return_state() and __sysreg_restore_el2_return_state()
gate the save/restore of VDISR_EL2 on ARM64_HAS_RAS_EXTN. That capability
is only registered when CONFIG_ARM64_RAS_EXTN is enabled. However,
HCR_EL2.AMO is part of HCR_GUEST_FLAGS and is set independently of that
configuration option. With AMO set, guest accesses to DISR_EL1 are
redirected to VDISR_EL2 on a RAS-capable host.

On such a host built with CONFIG_ARM64_RAS_EXTN=n, KVM skips saving and
restoring VDISR_EL2 when switching guest contexts. A value left by one
vCPU can therefore be observed by a subsequently scheduled vCPU on the
same physical CPU, including one from another VM. The guest's own
DISR_EL1 state is also not preserved correctly.

Use the host's sanitised ID_AA64PFR0_EL1.RAS field to decide whether to
save and restore VDISR_EL2, independently of CONFIG_ARM64_RAS_EXTN.
Introduce host_has_ras() and use it in both paths and ctxt_has_ras().
Both VHE and nVHE read id_aa64pfr0_el1_sys_val, the copy of the
sanitised ID register populated at KVM init time: VHE cannot call
read_sanitised_ftr_reg() from the world-switch path, as the cpufeature
lookup is neither cheap nor safe to instrument while running with the
KVM EL2 vector installed. Populate the copy in the common kvm_arm_init()
path so that it is also filled in VHE builds, where init_hyp_mode() is
skipped.

Fixes: c773ae2b3476 ("KVM: arm64: Save/Restore guest DISR_EL1")
Signed-off-by: Minhang Zhang <zhangminhang@kylinos.cn>
Cc: stable@vger.kernel.org
---
 arch/arm64/kvm/arm.c                       | 10 +++++++++-
 arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h | 25 ++++++++++++++++++++++---
 2 files changed, 31 insertions(+), 4 deletions(-)

diff --git a/arch/arm64/kvm/arm.c b/arch/arm64/kvm/arm.c
index a148e80d0aef..fc7ae86ca394 100644
--- a/arch/arm64/kvm/arm.c
+++ b/arch/arm64/kvm/arm.c
@@ -2835,7 +2835,6 @@ static u64 get_hyp_id_aa64pfr0_el1(void)
 
 static void kvm_hyp_init_symbols(void)
 {
-	kvm_nvhe_sym(id_aa64pfr0_el1_sys_val) = get_hyp_id_aa64pfr0_el1();
 	kvm_nvhe_sym(id_aa64pfr1_el1_sys_val) = read_sanitised_ftr_reg(SYS_ID_AA64PFR1_EL1);
 	kvm_nvhe_sym(id_aa64pfr2_el1_sys_val) = read_sanitised_ftr_reg(SYS_ID_AA64PFR2_EL1);
 	kvm_nvhe_sym(id_aa64isar0_el1_sys_val) = read_sanitised_ftr_reg(SYS_ID_AA64ISAR0_EL1);
@@ -3299,6 +3298,15 @@ static __init int kvm_arm_init(void)
 		return err;
 	}
 
+	/*
+	 * Populate the sanitised ID_AA64PFR0_EL1 copy for hyp code. Unlike
+	 * the rest of kvm_hyp_init_symbols(), this copy is also read by VHE
+	 * hyp code (host_has_ras()), so it must be filled in the common
+	 * path: init_hyp_mode() only runs when the kernel itself is not at
+	 * EL2.
+	 */
+	kvm_nvhe_sym(id_aa64pfr0_el1_sys_val) = get_hyp_id_aa64pfr0_el1();
+
 	if (!in_hyp_mode) {
 		err = init_hyp_mode();
 		if (err)
diff --git a/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h b/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
index 4a008c8a696b..3f3bc0af09d6 100644
--- a/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
+++ b/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
@@ -117,11 +117,30 @@ static inline bool ctxt_has_s1poe(struct kvm_cpu_context *ctxt)
 	return kvm_has_s1poe(kern_hyp_va(vcpu->kvm));
 }
 
+/*
+ * Whether the host implements RAS is a property of the hardware, not of
+ * CONFIG_ARM64_RAS_EXTN: ARM64_HAS_RAS_EXTN is only registered when that
+ * config is enabled, yet HCR_EL2.AMO is set unconditionally, so VDISR_EL2
+ * must be saved and restored whenever the host implements RAS.
+ *
+ * Read the sanitised ID_AA64PFR0_EL1.RAS field from the copy populated
+ * at KVM init time. VHE cannot call read_sanitised_ftr_reg() from the
+ * world-switch path: the cpufeature lookup is neither cheap nor safe to
+ * instrument while running with the KVM EL2 vector installed.
+ */
+static inline bool host_has_ras(void)
+{
+	u64 pfr0 = kvm_nvhe_sym(id_aa64pfr0_el1_sys_val);
+
+	return SYS_FIELD_GET(ID_AA64PFR0_EL1, RAS, pfr0) !=
+		ID_AA64PFR0_EL1_RAS_NI;
+}
+
 static inline bool ctxt_has_ras(struct kvm_cpu_context *ctxt)
 {
 	struct kvm_vcpu *vcpu;
 
-	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
+	if (!host_has_ras())
 		return false;
 
 	vcpu = ctxt_to_vcpu(ctxt);
@@ -208,7 +227,7 @@ static inline void __sysreg_save_el2_return_state(struct kvm_cpu_context *ctxt)
 	if (!has_vhe() && ctxt->__hyp_running_vcpu)
 		ctxt->regs.pstate	= read_sysreg_el2(SYS_SPSR);
 
-	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
+	if (!host_has_ras())
 		return;
 
 	if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))
@@ -361,7 +380,7 @@ static inline void __sysreg_restore_el2_return_state(struct kvm_cpu_context *ctx
 	write_sysreg_el2(ctxt->regs.pc,			SYS_ELR);
 	write_sysreg_el2(pstate,			SYS_SPSR);
 
-	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
+	if (!host_has_ras())
 		return;
 
 	if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))

-- 
2.25.1

