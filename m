From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 24 Dec 2026 19:50:53 +0200
Subject: [PATCH 1/3] KVM: nVMX: Restore VMX operation in SMM when no vmcs12
 is loaded
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-kvm-nvmx-smm-vmxon-v1-1-4be7f5c5a435@ahmedabdelfattah.dev>
References: <20261224-kvm-nvmx-smm-vmxon-v1-0-4be7f5c5a435@ahmedabdelfattah.dev>
In-Reply-To: <20261224-kvm-nvmx-smm-vmxon-v1-0-4be7f5c5a435@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Vitaly Kuznetsov <vkuznets@redhat.com>, 
 Jim Mattson <jmattson@google.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798134655; l=3094;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=xQSbrgMHJFmdMoz8CXq39tXv0o/oVzcN+8lbF2LAUcw=;
 b=Yw5qmjjw9l2kxiZTuqvnfyq1iIcye1uYzRq/9LwHOJFF3LOZp2p29pNuN4Xp36sdRcX7bzzpR
 ooRdu99Op4KBq7/FKEm/G5wenEST+3ltG4GRWRrVSkcbfjsL3CzY4f3
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Apply KVM_STATE_NESTED_SMM_VMXON in vmx_set_nested_state() before the
early return for a nested state without a vmcs12, and reject
KVM_STATE_NESTED_SMM_GUEST_MODE in such a state, as L2 can't be active
without a vmcs12.

A vCPU that executed VMXON but has no current VMCS, e.g. a hypervisor
that is idle or between VMCLEAR and VMPTRLD, saves a nested state without
a vmcs12.  If the vCPU is in SMM at that point, the state carries
KVM_STATE_NESTED_SMM_VMXON, but restoring it returns before the SMM flags
are processed.  The vCPU is left in VMX operation while in SMM, instead of
having VMX operation pending until RSM.  As a result, CR4 writes by the
SMI handler that KVM intercepts get #GP, as CR4.VMXE must be clear in SMM
but set in VMX operation, and so do CR0 writes that leave PE, PG or NE
clear, e.g. the handler can't set CR4.PAE or switch to protected mode
without paging.  KVM_GET_NESTED_STATE also stops reporting
KVM_STATE_NESTED_SMM_VMXON.

Only userspace that restores the vCPU events, i.e. SMM, before the nested
state can hit this, as KVM_SET_NESTED_STATE rejects SMM flags outside SMM.
The KVM selftests do; QEMU restores the nested state first.  Found by
inspection.

Rejecting KVM_STATE_NESTED_SMM_GUEST_MODE without a vmcs12 doesn't affect
states saved by KVM, as KVM sets it only if the SMI arrived while L2 was
active, which requires a vmcs12.

Fixes: a1b0c1c64dfe ("x86/kvm/nVMX: allow bare VMXON state migration")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 arch/x86/kvm/vmx/nested.c | 15 ++++++++-------
 1 file changed, 8 insertions(+), 7 deletions(-)

diff --git a/arch/x86/kvm/vmx/nested.c b/arch/x86/kvm/vmx/nested.c
index d0e09d59c416..d618891212c5 100644
--- a/arch/x86/kvm/vmx/nested.c
+++ b/arch/x86/kvm/vmx/nested.c
@@ -6945,11 +6945,17 @@ static int vmx_set_nested_state(struct kvm_vcpu *vcpu,
 	if (ret)
 		return ret;
 
+	if (kvm_state->hdr.vmx.smm.flags & KVM_STATE_NESTED_SMM_VMXON) {
+		vmx->nested.smm.vmxon = true;
+		vmx->nested.vmxon = false;
+	}
+
 	/* Empty 'VMXON' state is permitted if no VMCS loaded */
 	if (kvm_state->size < sizeof(*kvm_state) + sizeof(*vmcs12)) {
 		/* See vmx_has_valid_vmcs12.  */
 		if ((kvm_state->flags & KVM_STATE_NESTED_GUEST_MODE) ||
 		    (kvm_state->flags & KVM_STATE_NESTED_EVMCS) ||
+		    (kvm_state->hdr.vmx.smm.flags & KVM_STATE_NESTED_SMM_GUEST_MODE) ||
 		    (kvm_state->hdr.vmx.vmcs12_pa != INVALID_GPA))
 			return -EINVAL;
 		else
@@ -6977,13 +6983,8 @@ static int vmx_set_nested_state(struct kvm_vcpu *vcpu,
 		return -EINVAL;
 	}
 
-	if (kvm_state->hdr.vmx.smm.flags & KVM_STATE_NESTED_SMM_VMXON) {
-		vmx->nested.smm.vmxon = true;
-		vmx->nested.vmxon = false;
-
-		if (kvm_state->hdr.vmx.smm.flags & KVM_STATE_NESTED_SMM_GUEST_MODE)
-			vmx->nested.smm.guest_mode = true;
-	}
+	if (kvm_state->hdr.vmx.smm.flags & KVM_STATE_NESTED_SMM_GUEST_MODE)
+		vmx->nested.smm.guest_mode = true;
 
 	vmcs12 = get_vmcs12(vcpu);
 	if (copy_from_user(vmcs12, user_vmx_nested_state->vmcs12, sizeof(*vmcs12)))

-- 
2.55.0

