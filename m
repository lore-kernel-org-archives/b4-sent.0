From: Minhang Zhang <sesame_h@qq.com>
Date: Mon, 14 Dec 2026 17:22:37 +0800
Subject: [PATCH v5 2/3] KVM: arm64: Clear the guest's view of DISR_EL1 when
 RAS is hidden
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kvmarm-resend-v2-20261208-v5-2-1c651d25174b@qq.com>
References: <20261214-kvmarm-resend-v2-20261208-v5-0-1c651d25174b@qq.com>
In-Reply-To: <20261214-kvmarm-resend-v2-20261208-v5-0-1c651d25174b@qq.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797240159; l=2495;
 i=sesame_h@qq.com; s=20261208-kvmarm-qq; h=from:subject:message-id;
 bh=rgaunuHYtuhcq6QD0TtTDWxAKxt9FZQ6/GWxGYvDHN8=;
 b=dOHwkoF2L7/5Ywa6C3qtni+cwOnkc4HjvSjBSu6kBCrWPmrvWjAsuD70NvY12C3f21MpxNNRR
 1L92myPK+QnDNS8gjjIerssVdKgWlZjz4cm0TOAWQ3YAqGO38ZxaPHk
X-Developer-Key: i=sesame_h@qq.com; a=ed25519;
 pk=3LJtvnpnyAoAfSPUlwnVpl5KvsgRTVX/LO+lD7i9MMU=
X-Endpoint-Received: by B4 Relay for sesame_h@qq.com/20261208-kvmarm-qq with auth_id=1795
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Minhang Zhang <zhangminhang@kylinos.cn>

On a RAS-capable host, KVM saves VDISR_EL2 into the DISR_EL1 slot
and restores it on entry unless the guest hypervisor owns the vSError
state. This can restore a non-zero value even when userspace has
hidden FEAT_RAS from the guest.

Write zero to VDISR_EL2 on entry to such a guest so that it sees a
clear DISR_EL1. Skip the corresponding read on exit. For guests with
RAS, keep selecting the saved register according to the vSError state
in use.

The nVHE host takes SErrors directly with HCR_EL2.AMO and
HCRX_EL2.TMEA clear. Skip switching VDISR_EL2 for the host as well,
avoiding unnecessary traps when running under nested virtualisation.

Fixes: 18fbc24707db ("KVM: arm64: nv: Use guest hypervisor's vSError state")
Suggested-by: Marc Zyngier <maz@kernel.org>
Signed-off-by: Minhang Zhang <zhangminhang@kylinos.cn>
---
 arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h | 15 ++++++++-------
 1 file changed, 8 insertions(+), 7 deletions(-)

diff --git a/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h b/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
index 4a008c8a696b..f8284b241e4f 100644
--- a/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
+++ b/arch/arm64/kvm/hyp/include/hyp/sysreg-sr.h
@@ -208,12 +208,12 @@ static inline void __sysreg_save_el2_return_state(struct kvm_cpu_context *ctxt)
 	if (!has_vhe() && ctxt->__hyp_running_vcpu)
 		ctxt->regs.pstate	= read_sysreg_el2(SYS_SPSR);
 
-	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
+	if (!(ctxt_has_ras(ctxt) && ctxt_is_guest(ctxt)))
 		return;
 
 	if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))
 		ctxt_sys_reg(ctxt, DISR_EL1) = read_sysreg_s(SYS_VDISR_EL2);
-	else if (ctxt_has_ras(ctxt))
+	else
 		ctxt_sys_reg(ctxt, VDISR_EL2) = read_sysreg_s(SYS_VDISR_EL2);
 }
 
@@ -361,15 +361,16 @@ static inline void __sysreg_restore_el2_return_state(struct kvm_cpu_context *ctx
 	write_sysreg_el2(ctxt->regs.pc,			SYS_ELR);
 	write_sysreg_el2(pstate,			SYS_SPSR);
 
-	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN))
+	if (!cpus_have_final_cap(ARM64_HAS_RAS_EXTN) ||
+	    !ctxt_is_guest(ctxt))
 		return;
 
-	if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))
+	if (!ctxt_has_ras(ctxt))
+		vdisr = 0;
+	else if (!vserror_state_is_nested(ctxt_to_vcpu(ctxt)))
 		vdisr = ctxt_sys_reg(ctxt, DISR_EL1);
-	else if (ctxt_has_ras(ctxt))
-		vdisr = ctxt_sys_reg(ctxt, VDISR_EL2);
 	else
-		vdisr = 0;
+		vdisr = ctxt_sys_reg(ctxt, VDISR_EL2);
 
 	write_sysreg_s(vdisr, SYS_VDISR_EL2);
 }

-- 
2.25.1

