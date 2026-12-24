From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Subject: [PATCH 0/3] KVM: nVMX: Fix KVM_SET_NESTED_STATE in SMM without a
 current VMCS
Date: Thu, 24 Dec 2026 19:50:52 +0200
Message-Id: <20261224-kvm-nvmx-smm-vmxon-v1-0-4be7f5c5a435@ahmedabdelfattah.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrDtggkTrVaQLjVMdS6JkNAji3
 Y129fgW7z9AKDAJ1NkBgSILzz5BvTKwY+sHQu6TQefaKK0M/qJDH92O4hymnT12FbVFX5p3VVp
 IxyXQl/cn2nz+lq2byK53Cc7zAu1AfTx2AAAA
X-Change-ID: 20261216-kvm-nvmx-smm-vmxon-b8ea4d76987c
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Vitaly Kuznetsov <vkuznets@redhat.com>, 
 Jim Mattson <jmattson@google.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798134655; l=2725;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=lHGqQA/Qotxp68DD8RFXP58UvRBJCtNtUqB8uv7+OFk=;
 b=slFGj835ntdrpbL7f5hzMnhsXVSFzG2CE6ZEvxh/fcYywvzMgP2MU0mztqgdqov/PBVRekf6B
 WdgCGHYXDsmD4WUoWLFQ0llKGn1Qfd6md84846XxO7/ZUppu6cvubMN
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

KVM_SET_NESTED_STATE returns before it processes the SMM flags when the
state has no vmcs12, i.e. when the vCPU executed VMXON but has no
current VMCS.  A vCPU saved in SMM in that state comes back in VMX
operation while still in SMM, so the SMI handler's intercepted CR4
writes get #GP.  Patch 1 fixes that.  Patch 2 adds a nested state round
trip to nested_set_state_test, and patch 3 adds an smm_test stage that
saves and restores the vCPU in SMM before a VMCS is loaded, then writes
CR4 from the SMI handler.

Only userspace that restores the vCPU events before the nested state can
hit this, e.g. the selftests' vcpu_load_state().  QEMU restores the
nested state first, so for any vCPU saved in SMM in VMX operation,
KVM_SET_NESTED_STATE fails with -EINVAL, as the vCPU isn't in SMM yet.
That's a separate problem, which this series doesn't change.

KVM still accepts a state in SMM that has a VMXON region but not
KVM_STATE_NESTED_SMM_VMXON, with or without a vmcs12, and leaves the
vCPU in VMX operation in SMM.  KVM never saves such a state, and
rejecting it would change the ABI for both cases, so I left it alone.

Tested on an Intel Core i7-7700HQ (Kaby Lake, no APICv), with the
patched kernel running in a KVM guest and the selftests running inside
it, i.e. with KVM on nested VMX.  Without patch 1, nested_set_state_test
fails, as KVM_GET_NESTED_STATE no longer reports
KVM_STATE_NESTED_SMM_VMXON, and smm_test gets KVM_EXIT_SHUTDOWN at the
new stage (the #GP is delivered through the IDT KVM sets up on SMM
entry, which has a limit of 0).  Both pass with it.

The x86 KVM selftests, built from kvm-x86/next, and kvm-unit-tests (with
kvm.force_emulation_prefix=1) give the same results with and without the
series.  On this setup, vmx_preemption_timer_test and kvm-unit-tests'
vmx fail intermittently and vmx_vmcs_shadow_test times out, with and
without the series.  Also built with KVM_INTEL=m, KVM_AMD=m and
KVM_WERROR=y, plus KVM_SMM, KVM_XEN and KVM_HYPERV.

---
Ahmed Abdelfattah (3):
      KVM: nVMX: Restore VMX operation in SMM when no vmcs12 is loaded
      KVM: selftests: Test restoring nested VMX state in SMM without a vmcs12
      KVM: selftests: Test SMM in VMX operation without a current VMCS

 arch/x86/kvm/vmx/nested.c                          | 15 ++++----
 .../selftests/kvm/x86/nested_set_state_test.c      | 44 ++++++++++++++++++++++
 tools/testing/selftests/kvm/x86/smm_test.c         | 36 ++++++++++++------
 3 files changed, 77 insertions(+), 18 deletions(-)
---
base-commit: f03e9a4f0579f53cb258933107a4788bc67c98b5
change-id: 20261216-kvm-nvmx-smm-vmxon-b8ea4d76987c

Best regards,
--  
Ahmed Abdelfattah <me@ahmedabdelfattah.dev>

