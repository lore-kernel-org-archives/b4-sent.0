From: Minhang Zhang <sesame_h@qq.com>
Date: Fri, 11 Dec 2026 14:32:28 +0800
Subject: [PATCH v4 2/3] KVM: arm64: Discard guest deferred errors when RAS
 is hidden
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-kvmarm-resend-v2-20261208-v4-2-a0e7d79a6ac0@qq.com>
References: <20261211-kvmarm-resend-v2-20261208-v4-0-a0e7d79a6ac0@qq.com>
In-Reply-To: <20261211-kvmarm-resend-v2-20261208-v4-0-a0e7d79a6ac0@qq.com>
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Cornelia Huck <cohuck@redhat.com>
Cc: Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, James Morse <james.morse@arm.com>, 
 Ben Horgan <ben.horgan@arm.com>, linux-arm-kernel@lists.infradead.org, 
 kvmarm@lists.linux.dev, stable@vger.kernel.org, 
 Minhang Zhang <zhangminhang@kylinos.cn>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796970749; l=2162;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=XAF3h+JvaCtqP71e4Wnr96NXzUXweVzIW6VRwoPYicQ=;
 b=MaD1OsoAoIQZwpTJg0aQuf2qz2dMiJkzw7aqM9LPL0VUKF8OrNfcnWwkvZZWtOQLIQyrgkWRM
 DpLGm8SureiAdxrr5Jd41LhDFM30JH7ziJUFD1Mf0wt2wqVnkG08E+6
X-Developer-Key: i=sesame_h@qq.com; a=ed25519;
 pk=3LJtvnpnyAoAfSPUlwnVpl5KvsgRTVX/LO+lD7i9MMU=
X-Endpoint-Received: by B4 Relay for sesame_h@qq.com/20261208-kvmarm-qq with auth_id=1795
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Minhang Zhang <zhangminhang@kylinos.cn>

On a RAS-capable host, userspace can hide FEAT_RAS from the VM. KVM
still switches VDISR_EL2 in that case. Outside the nested vSError path,
the hardware value is saved in the DISR_EL1 slot and restored on the
next entry.

Do not preserve this deferred error state for a guest that is not
exposed to FEAT_RAS. Skip sampling VDISR_EL2 on exit and explicitly
clear the hardware register on entry, rather than restoring a saved
value. Keep the host capability check before accessing the register.

Apply this rule only to guest contexts. nVHE uses the same return-state
helpers for the host, whose state must remain independent of the
running VM's advertised features. Leave the userspace register
interface and vSError injection unchanged.

Fixes: 1fab657cb2a0 ("KVM: arm64: Make ID_AA64PFR0_EL1.RAS writable")
Signed-off-by: Minhang Zhang <zhangminhang@kylinos.cn>
---
 arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h b/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
index 4a008c8a696b..6cf4c503bcad 100644
--- a/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
+++ b/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
@@ -211,6 +211,10 @@ static inline void __sysreg_save_el2_return_state(struct kvm_cpu_context *ctxt)
 	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
 		return;
 
+	/* Discard the guest's deferred error state if RAS is hidden. */
+	if (ctxt_is_guest(ctxt) && !ctxt_has_ras(ctxt))
+		return;
+
 	if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))
 		ctxt_sys_reg(ctxt, DISR_EL1) = read_sysreg_s(SYS_VDISR_EL2);
 	else if (ctxt_has_ras(ctxt))
@@ -364,7 +368,9 @@ static inline void __sysreg_restore_el2_return_state(struct kvm_cpu_context *ctx
 	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
 		return;
 
-	if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))
+	if (ctxt_is_guest(ctxt) && !ctxt_has_ras(ctxt))
+		vdisr = 0;
+	else if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))
 		vdisr = ctxt_sys_reg(ctxt, DISR_EL1);
 	else if (ctxt_has_ras(ctxt))
 		vdisr = ctxt_sys_reg(ctxt, VDISR_EL2);

-- 
2.25.1

