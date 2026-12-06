From: Xuheng Li <xuheng@cs.columbia.edu>
Date: Sun, 06 Dec 2026 21:23:50 +0000
Subject: [PATCH v2 1/2] KVM: arm64: vgic-v3: Use the minimal BPR for the
 emulated active priority
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-vgic-v3-active-priority-v2-1-5319af0896d2@cs.columbia.edu>
References: <20261206-vgic-v3-active-priority-v2-0-5319af0896d2@cs.columbia.edu>
In-Reply-To: <20261206-vgic-v3-active-priority-v2-0-5319af0896d2@cs.columbia.edu>
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Eric Auger <eric.auger@redhat.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Sean Christopherson <seanjc@google.com>, Shuah Khan <shuah@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, kvmarm@lists.linux.dev, 
 kvm@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Xuheng Li <xuheng@cs.columbia.edu>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796592248; l=4518;
 i=xuheng@cs.columbia.edu; s=20261028; h=from:subject:message-id;
 bh=rMD1Cn8usGnCkR9hIfInJIK0TGEbYxIjuA0aiGujPIk=;
 b=uvnTQQMy0YAGrHKHsDszgWMpN2ZJiG8B8cTD7vDcN60QRSSWnUIb1sDsyx3+7MmzMg8KEKUL1
 C9N55ca9Io/C9TByCDJKK51a7FlWIHff8JOcG2yLIfTpXfFGiA3NoVR
X-Developer-Key: i=xuheng@cs.columbia.edu; a=ed25519;
 pk=L1HVV+goqxYmEMO/OXakL6uf9isSpgk2QrLlFqyZ2Qs=
X-Endpoint-Received: by B4 Relay for xuheng@cs.columbia.edu/20261028 with auth_id=1349
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When KVM traps the guest's GIC CPU interface accesses and emulates a
read of ICC_IAR{0,1}_EL1, __vgic_v3_set_active_priority() sets a bit in
ICH_AP{0,1}Rn_EL2 for the acknowledged interrupt. It picks that bit from
the priority after masking it with the guest's binary point (BPR). The
architecture uses the priority at the minimum binary point instead, as
the comment above the function says.

So with a BPR above the minimum, the wrong bit gets set. For example,
with ICC_BPR1_EL1 = 7, acknowledging an interrupt at priority 0x78 sets
bit 0 of ICC_AP1R0_EL1 instead of bit 15, and ICC_RPR_EL1 reads 0x00
instead of 0x78. While that interrupt is active, nothing can preempt it.

Fix this by using the unmasked priority. Also update the two checks that
compare against the active priority: the preemption check in
__vgic_v3_read_iar() now masks both priorities with the current BPR, and
__vgic_v3_write_eoir() compares the list register's priority at the
minimum binary point.

Fixes: 132a324ab62f ("KVM: arm64: vgic-v3: Add ICV_IAR1_EL1 handler")
Signed-off-by: Xuheng Li <xuheng@cs.columbia.edu>
---
 arch/arm64/kvm/hyp/vgic-v3-sr.c | 36 ++++++++++++++++++++++--------------
 1 file changed, 22 insertions(+), 14 deletions(-)

diff --git a/arch/arm64/kvm/hyp/vgic-v3-sr.c b/arch/arm64/kvm/hyp/vgic-v3-sr.c
index 2dfb5ff9db57..f58817967ab0 100644
--- a/arch/arm64/kvm/hyp/vgic-v3-sr.c
+++ b/arch/arm64/kvm/hyp/vgic-v3-sr.c
@@ -608,11 +608,9 @@ static int __vgic_v3_get_highest_active_priority(void)
 		 * The ICH_AP0Rn_EL2 and ICH_AP1Rn_EL2 registers
 		 * contain the active priority levels for this VCPU
 		 * for the maximum number of supported priority
-		 * levels, and we return the full priority level only
-		 * if the BPR is programmed to its minimum, otherwise
-		 * we return a combination of the priority level and
-		 * subpriority, as determined by the setting of the
-		 * BPR, but without the full subpriority.
+		 * levels, each recorded as its priority group for the
+		 * minimal BPR. Return the highest of them, as
+		 * GetHighestActiveVPriority() does.
 		 */
 		val  = __vgic_v3_read_ap0rn(i);
 		val |= __vgic_v3_read_ap1rn(i);
@@ -669,14 +667,13 @@ static u8 __vgic_v3_pri_to_pre(u8 pri, u32 vmcr, int grp)
  * matter what the guest does with its BPR, we can always set/get the
  * same value of a priority.
  */
-static void __vgic_v3_set_active_priority(u8 pri, u32 vmcr, int grp)
+static void __vgic_v3_set_active_priority(u8 pri, int grp)
 {
-	u8 pre, ap;
+	u8 ap;
 	u32 val;
 	int apr;
 
-	pre = __vgic_v3_pri_to_pre(pri, vmcr, grp);
-	ap = pre >> __vgic_v3_bpr_min();
+	ap = pri >> __vgic_v3_bpr_min();
 	apr = ap / 32;
 
 	if (!grp) {
@@ -730,7 +727,7 @@ static void __vgic_v3_read_iar(struct kvm_vcpu *vcpu, u32 vmcr, int rt)
 {
 	u64 lr_val;
 	u8 lr_prio, pmr;
-	int lr, grp;
+	int lr, grp, hap;
 
 	grp = __vgic_v3_get_group(vcpu);
 
@@ -746,13 +743,20 @@ static void __vgic_v3_read_iar(struct kvm_vcpu *vcpu, u32 vmcr, int rt)
 	if (pmr <= lr_prio)
 		goto spurious;
 
-	if (__vgic_v3_get_highest_active_priority() <= __vgic_v3_pri_to_pre(lr_prio, vmcr, grp))
+	/*
+	 * Only an interrupt whose group priority is higher than that of the
+	 * running priority can preempt it, both taken with the current BPR
+	 * (CanSignalVirtualInt()).
+	 */
+	hap = __vgic_v3_get_highest_active_priority();
+	if (hap != GICv3_IDLE_PRIORITY &&
+	    __vgic_v3_pri_to_pre(hap, vmcr, grp) <= __vgic_v3_pri_to_pre(lr_prio, vmcr, grp))
 		goto spurious;
 
 	lr_val &= ~ICH_LR_STATE;
 	lr_val |= ICH_LR_ACTIVE_BIT;
 	__gic_v3_set_lr(lr_val, lr);
-	__vgic_v3_set_active_priority(lr_prio, vmcr, grp);
+	__vgic_v3_set_active_priority(lr_prio, grp);
 	vcpu_set_reg(vcpu, rt, lr_val & ICH_LR_VIRTUAL_ID_MASK);
 	return;
 
@@ -837,9 +841,13 @@ static void __vgic_v3_write_eoir(struct kvm_vcpu *vcpu, u32 vmcr, int rt)
 
 	lr_prio = (lr_val & ICH_LR_PRIORITY_MASK) >> ICH_LR_PRIORITY_SHIFT;
 
-	/* If priorities or group do not match, the guest has fscked-up. */
+	/*
+	 * If priorities or group do not match, the guest has fscked-up. The
+	 * dropped priority was recorded as the LR's priority group for the
+	 * minimal BPR (VirtualWriteEOIR{0,1}()).
+	 */
 	if (grp != !!(lr_val & ICH_LR_GROUP) ||
-	    __vgic_v3_pri_to_pre(lr_prio, vmcr, grp) != act_prio)
+	    (lr_prio & (GENMASK(7, 0) << __vgic_v3_bpr_min())) != act_prio)
 		return;
 
 	/* Let's now perform the deactivation */

-- 
2.53.0

