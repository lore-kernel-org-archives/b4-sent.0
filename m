From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 17 Dec 2026 12:40:15 +0200
Subject: [PATCH 2/2] KVM: selftests: Verify the MSR filter applies to
 fastpath MSR writes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-kvm-msr-filter-fastpath-v1-2-0b71a18a249b@ahmedabdelfattah.dev>
References: <20261217-kvm-msr-filter-fastpath-v1-0-0b71a18a249b@ahmedabdelfattah.dev>
In-Reply-To: <20261217-kvm-msr-filter-fastpath-v1-0-0b71a18a249b@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Alexander Graf <graf@amazon.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797504016; l=3051;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=20KkDF+XnTnchSrB/gFphGUUu/5e0fddUkc0ut70vnI=;
 b=0aviCpAGvrv1xXITVOY3aXSwr8ao9NYHF2RuumWNfNLFlPztAR0FyIcZPRbeBPasZpym42uO+
 1nTZf5if0d7A9fc5vBKKk2zwa/xnE6FZEVNoNhGOGtJLBCg6O3/JoFP
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a testcase to userspace_msr_exit_test that denies writes to
MSR_IA32_TSC_DEADLINE, which KVM handles in its VM-Exit fastpath, and
verify that a guest WRMSR exits to userspace with
KVM_MSR_EXIT_REASON_FILTER.

Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 .../selftests/kvm/x86/userspace_msr_exit_test.c    | 46 ++++++++++++++++++++++
 1 file changed, 46 insertions(+)

diff --git a/tools/testing/selftests/kvm/x86/userspace_msr_exit_test.c b/tools/testing/selftests/kvm/x86/userspace_msr_exit_test.c
index 2808ce727e5f..302e58164c19 100644
--- a/tools/testing/selftests/kvm/x86/userspace_msr_exit_test.c
+++ b/tools/testing/selftests/kvm/x86/userspace_msr_exit_test.c
@@ -66,6 +66,19 @@ struct kvm_msr_filter filter_gs = {
 	},
 };
 
+struct kvm_msr_filter filter_tsc_deadline = {
+	.flags = KVM_MSR_FILTER_DEFAULT_ALLOW,
+	.ranges = {
+		{
+			.flags = KVM_MSR_FILTER_WRITE,
+			.nmsrs = 1,
+			/* KVM handles writes to this MSR in its fastpath. */
+			.base = MSR_IA32_TSC_DEADLINE,
+			.bitmap = (u8 *)&deny_bits,
+		},
+	},
+};
+
 static u64 msr_non_existent_data;
 static int guest_exception_count;
 static u32 msr_reads, msr_writes;
@@ -352,6 +365,12 @@ static void guest_code_permission_bitmap(void)
 	GUEST_DONE();
 }
 
+static void guest_code_filter_fastpath(void)
+{
+	wrmsr(MSR_IA32_TSC_DEADLINE, 0);
+	GUEST_DONE();
+}
+
 static void __guest_gp_handler(struct ex_regs *regs,
 			       char *r_start, char *r_end,
 			       char *w_start, char *w_end)
@@ -446,6 +465,11 @@ static void process_wrmsr(struct kvm_vcpu *vcpu, u32 msr_index)
 	case MSR_NON_EXISTENT:
 		msr_non_existent_data = run->msr.data;
 		break;
+	case MSR_IA32_TSC_DEADLINE:
+		TEST_ASSERT(run->msr.reason == KVM_MSR_EXIT_REASON_FILTER,
+			    "Unexpected reason (%d), expected KVM_MSR_EXIT_REASON_FILTER",
+			    run->msr.reason);
+		break;
 	default:
 		TEST_ASSERT(false, "Unexpected MSR: 0x%04x", run->msr.index);
 	}
@@ -693,6 +717,28 @@ KVM_ONE_VCPU_TEST(user_msr, msr_permission_bitmap, guest_code_permission_bitmap)
 	run_guest_then_process_ucall_done(vcpu);
 }
 
+/*
+ * Verify that the MSR filter also applies to MSRs that KVM handles in its
+ * VM-Exit fastpath, i.e. that a denied write exits to userspace.
+ */
+KVM_ONE_VCPU_TEST(user_msr, msr_filter_fastpath, guest_code_filter_fastpath)
+{
+	struct kvm_vm *vm = vcpu->vm;
+	int rc;
+
+	rc = kvm_check_cap(KVM_CAP_X86_USER_SPACE_MSR);
+	TEST_ASSERT(rc, "KVM_CAP_X86_USER_SPACE_MSR is available");
+	vm_enable_cap(vm, KVM_CAP_X86_USER_SPACE_MSR, KVM_MSR_EXIT_REASON_FILTER);
+
+	rc = kvm_check_cap(KVM_CAP_X86_MSR_FILTER);
+	TEST_ASSERT(rc, "KVM_CAP_X86_MSR_FILTER is available");
+
+	vm_ioctl(vm, KVM_X86_SET_MSR_FILTER, &filter_tsc_deadline);
+
+	run_guest_then_process_wrmsr(vcpu, MSR_IA32_TSC_DEADLINE);
+	run_guest_then_process_ucall_done(vcpu);
+}
+
 #define test_user_exit_msr_ioctl(vm, cmd, arg, flag, valid_mask)	\
 ({									\
 	int r = __vm_ioctl(vm, cmd, arg);				\

-- 
2.55.0

