From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 24 Dec 2026 19:50:54 +0200
Subject: [PATCH 2/3] KVM: selftests: Test restoring nested VMX state in SMM
 without a vmcs12
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-kvm-nvmx-smm-vmxon-v1-2-4be7f5c5a435@ahmedabdelfattah.dev>
References: <20261224-kvm-nvmx-smm-vmxon-v1-0-4be7f5c5a435@ahmedabdelfattah.dev>
In-Reply-To: <20261224-kvm-nvmx-smm-vmxon-v1-0-4be7f5c5a435@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Vitaly Kuznetsov <vkuznets@redhat.com>, 
 Jim Mattson <jmattson@google.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798134655; l=2676;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=bKxj5NMqf1SuTOj3swK52dWgpCD5zFVATeWgJrVUMRE=;
 b=QTRE+IEiAP5VF21h1MBuNpMs1t9GxKvuNEBqgw1APqwxNoF3K9B+WFfLEnMwY2/4/hq1OjNL5
 b7bCI2b22lyDBi9du7lGCVFyuT/qKdvTreBx6owGlrdvV4oH7Hpn5Aq
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Put the vCPU in SMM, restore a nested VMX state with
KVM_STATE_NESTED_SMM_VMXON but without a vmcs12, and verify that
KVM_GET_NESTED_STATE reports the same SMM flags.  Also verify that
KVM_STATE_NESTED_SMM_GUEST_MODE is rejected in such a state.

Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 .../selftests/kvm/x86/nested_set_state_test.c      | 44 ++++++++++++++++++++++
 1 file changed, 44 insertions(+)

diff --git a/tools/testing/selftests/kvm/x86/nested_set_state_test.c b/tools/testing/selftests/kvm/x86/nested_set_state_test.c
index 831380732671..269e6072b7cf 100644
--- a/tools/testing/selftests/kvm/x86/nested_set_state_test.c
+++ b/tools/testing/selftests/kvm/x86/nested_set_state_test.c
@@ -84,6 +84,45 @@ void set_default_vmx_state(struct kvm_nested_state *state, int size)
 	set_revision_id_for_vmcs12(state, VMCS12_REVISION);
 }
 
+/*
+ * Verify that KVM restores VMX operation in SMM, i.e. the SMM flags, when the
+ * state has no vmcs12 because no VMCS is loaded.
+ */
+static void test_vmx_nested_state_smm(struct kvm_vcpu *vcpu,
+				      struct kvm_nested_state *state,
+				      int state_sz)
+{
+	struct kvm_vcpu_events events;
+
+	vcpu_events_get(vcpu, &events);
+	events.flags |= KVM_VCPUEVENT_VALID_SMM;
+	events.smi.smm = 1;
+	vcpu_events_set(vcpu, &events);
+
+	set_default_vmx_state(state, state_sz);
+	state->size = sizeof(*state);
+	state->flags = 0;
+	state->hdr.vmx.vmcs12_pa = -1ull;
+	state->hdr.vmx.smm.flags = KVM_STATE_NESTED_SMM_VMXON;
+	test_nested_state(vcpu, state);
+
+	vcpu_nested_state_get(vcpu, state);
+	TEST_ASSERT_EQ(state->size, sizeof(*state));
+	TEST_ASSERT_EQ(state->flags, 0);
+	TEST_ASSERT_EQ(state->hdr.vmx.vmxon_pa, 0x1000);
+	TEST_ASSERT_EQ(state->hdr.vmx.vmcs12_pa, -1ull);
+	TEST_ASSERT_EQ(state->hdr.vmx.smm.flags, KVM_STATE_NESTED_SMM_VMXON);
+
+	/* SMM guest mode is invalid without a vmcs12. */
+	set_default_vmx_state(state, state_sz);
+	state->size = sizeof(*state);
+	state->flags = 0;
+	state->hdr.vmx.vmcs12_pa = -1ull;
+	state->hdr.vmx.smm.flags = KVM_STATE_NESTED_SMM_VMXON |
+				   KVM_STATE_NESTED_SMM_GUEST_MODE;
+	test_nested_state_expect_einval(vcpu, state);
+}
+
 void test_vmx_nested_state(struct kvm_vcpu *vcpu)
 {
 	/* Add a page for VMCS12. */
@@ -245,6 +284,11 @@ void test_vmx_nested_state(struct kvm_vcpu *vcpu)
 	TEST_ASSERT_EQ(state->hdr.vmx.vmcs12_pa, -1ull);
 	TEST_ASSERT_EQ(state->flags, 0);
 
+	if (kvm_has_cap(KVM_CAP_X86_SMM))
+		test_vmx_nested_state_smm(vcpu, state, state_sz);
+	else
+		pr_info("SMM not supported, skipping SMM nested state tests\n");
+
 	free(state);
 }
 

-- 
2.55.0

