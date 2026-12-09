From: Minhang Zhang <sesame_h@qq.com>
Date: Wed, 09 Dec 2026 09:06:32 +0800
Subject: [PATCH RESEND v2 2/3] KVM: arm64: Save/Restore guest DISR_EL1
 whenever the host has RAS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-kvmarm-resend-v2-20261208-v2-2-d5668bd97691@qq.com>
References: <20261209-kvmarm-resend-v2-20261208-v2-0-d5668bd97691@qq.com>
In-Reply-To: <20261209-kvmarm-resend-v2-20261208-v2-0-d5668bd97691@qq.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796778398; l=3716;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=No5Raoax87Iq5/t2TkLC4tyr1JTR3jt89uaKOKjH3co=;
 b=jtDIyemiZjmi8oNc+oQxK531ltkWJnFwa/cUaO0z0xX4pUNW3HHlf1jTluRqOAViT4HRtj6FS
 Qga9UU6p4D7De36BhB4tiV/5K1mTI5hptVYYGqMoH1K3PDlsMldITIH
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
VHE reads the host's sanitised feature register table directly, while
nVHE uses id_aa64pfr0_el1_sys_val, the copy populated at hyp init.
has_vhe() is a compile-time constant in hyp code, so each object only
references the implementation available in its execution environment.

Fixes: c773ae2b3476 ("KVM: arm64: Save/Restore guest DISR_EL1")
Signed-off-by: Minhang Zhang <zhangminhang@kylinos.cn>
Cc: stable@vger.kernel.org
---
 arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h | 30 +++++++++++++++++++++++++++---
 1 file changed, 27 insertions(+), 3 deletions(-)

diff --git a/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h b/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
index 4a008c8a696b..e90040d4c53c 100644
--- a/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
+++ b/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
@@ -117,11 +117,35 @@ static inline bool ctxt_has_s1poe(struct kvm_cpu_context *ctxt)
 	return kvm_has_s1poe(kern_hyp_va(vcpu->kvm));
 }
 
+/*
+ * Whether the host implements RAS is a property of the hardware, not of
+ * CONFIG_ARM64_RAS_EXTN: ARM64_HAS_RAS_EXTN is only registered when that
+ * config is enabled, yet HCR_EL2.AMO is set unconditionally, so VDISR_EL2
+ * must be saved and restored whenever the host implements RAS.
+ *
+ * Read the sanitised ID_AA64PFR0_EL1.RAS field. VHE can reach the host's
+ * sanitised register table directly; nVHE cannot, so it uses the copy made
+ * at hyp init time. has_vhe() is a compile-time constant in hyp code, so
+ * each object only references the branch it can link against.
+ */
+static inline bool host_has_ras(void)
+{
+	u64 pfr0;
+
+	if (has_vhe())
+		pfr0 = read_sanitised_ftr_reg(SYS_ID_AA64PFR0_EL1);
+	else
+		pfr0 = kvm_nvhe_sym(id_aa64pfr0_el1_sys_val);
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
@@ -208,7 +232,7 @@ static inline void __sysreg_save_el2_return_state(struct kvm_cpu_context *ctxt)
 	if (!has_vhe() && ctxt->__hyp_running_vcpu)
 		ctxt->regs.pstate	= read_sysreg_el2(SYS_SPSR);
 
-	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
+	if (!host_has_ras())
 		return;
 
 	if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))
@@ -361,7 +385,7 @@ static inline void __sysreg_restore_el2_return_state(struct kvm_cpu_context *ctx
 	write_sysreg_el2(ctxt->regs.pc,			SYS_ELR);
 	write_sysreg_el2(pstate,			SYS_SPSR);
 
-	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
+	if (!host_has_ras())
 		return;
 
 	if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))

-- 
2.25.1

