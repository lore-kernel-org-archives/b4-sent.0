From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Sun, 20 Dec 2026 13:04:09 +0200
Subject: [PATCH 3/3] KVM: selftests: Test emulated MOV from a segment
 register, SLDT and STR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-kvm-emulate-store-sreg-v1-3-60d4c67cf162@ahmedabdelfattah.dev>
References: <20261220-kvm-emulate-store-sreg-v1-0-60d4c67cf162@ahmedabdelfattah.dev>
In-Reply-To: <20261220-kvm-emulate-store-sreg-v1-0-60d4c67cf162@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Nadav Amit <nadav.amit@gmail.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797764648; l=5309;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=ZBUBrWUIvL5tjsW1CiUSU1IhAaaf2b5DDCAHA3nrnR8=;
 b=vojZ3QbZE4tz/iZUXf5Lz5OQ4tgN5uk2gW0EIXTOnidxUrDELQ2i+5DyOVaMRWOi6JSY0gbe1
 QLisJUnmCW+C8ojbG/HqvDHHSSDwo4KAev04OBWnFSDcMcKnDWS3kyT
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a test that executes MOV from a segment register, SLDT and STR with
16-, 32- and 64-bit operand size, to memory and to a register, natively
and with forced emulation, and checks that the emulator writes the same
value as the CPU.  Also check that a store to the last two bytes of a page,
with the next page not present, doesn't fault when emulated, as it doesn't
on the CPU.

Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 tools/testing/selftests/kvm/Makefile.kvm          |   1 +
 tools/testing/selftests/kvm/x86/store_sreg_test.c | 119 ++++++++++++++++++++++
 2 files changed, 120 insertions(+)

diff --git a/tools/testing/selftests/kvm/Makefile.kvm b/tools/testing/selftests/kvm/Makefile.kvm
index 68da5c6cdc43..71e54af7f95f 100644
--- a/tools/testing/selftests/kvm/Makefile.kvm
+++ b/tools/testing/selftests/kvm/Makefile.kvm
@@ -127,6 +127,7 @@ TEST_GEN_PROGS_x86 += x86/set_sregs_test
 TEST_GEN_PROGS_x86 += x86/smaller_maxphyaddr_emulation_test
 TEST_GEN_PROGS_x86 += x86/smm_test
 TEST_GEN_PROGS_x86 += x86/state_test
+TEST_GEN_PROGS_x86 += x86/store_sreg_test
 TEST_GEN_PROGS_x86 += x86/vmx_preemption_timer_test
 TEST_GEN_PROGS_x86 += x86/svm_vmcall_test
 TEST_GEN_PROGS_x86 += x86/svm_int_ctl_test
diff --git a/tools/testing/selftests/kvm/x86/store_sreg_test.c b/tools/testing/selftests/kvm/x86/store_sreg_test.c
new file mode 100644
index 000000000000..a9ec418e1990
--- /dev/null
+++ b/tools/testing/selftests/kvm/x86/store_sreg_test.c
@@ -0,0 +1,119 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Verify that KVM's emulator writes what the CPU writes for MOV from a segment
+ * register, SLDT and STR, with every operand size and with both register and
+ * memory destinations, and that it doesn't access memory beyond the 16-bit
+ * memory operand.
+ */
+#include "test_util.h"
+#include "kvm_util.h"
+#include "processor.h"
+
+/* ModRM 0x00 and 0x08 encode (%rax), 0xc0 and 0xc8 encode %rax/%eax/%ax. */
+#define MOV_ES_MEM	".byte 0x8c, 0x00"
+#define MOV_ES_REG	".byte 0x8c, 0xc0"
+#define SLDT_MEM	".byte 0x0f, 0x00, 0x00"
+#define SLDT_REG	".byte 0x0f, 0x00, 0xc0"
+#define STR_MEM		".byte 0x0f, 0x00, 0x08"
+#define STR_REG		".byte 0x0f, 0x00, 0xc8"
+
+#define OSZ16		".byte 0x66\n\t"
+#define OSZ32		""
+#define OSZ64		".byte 0x48\n\t"
+
+/* A memory destination only ever gets the 16-bit selector. */
+#define guest_test_mem(name, insn)					\
+({									\
+	u64 val = -1ull, ex_val = -1ull;				\
+									\
+	asm volatile(insn :: "a"(&ex_val) : "memory");			\
+	__GUEST_ASSERT(ex_val >> 16 == 0xffffffffffffull,		\
+		       "CPU wrote 0x%lx for %s", ex_val, name);		\
+	asm volatile(KVM_FEP insn :: "a"(&val) : "memory");		\
+	__GUEST_ASSERT(val == ex_val, "Wanted 0x%lx for %s, got 0x%lx",	\
+		       ex_val, name, val);				\
+})
+
+#define guest_test_reg(name, insn)					\
+({									\
+	u64 val = -1ull, ex_val = -1ull;				\
+									\
+	asm volatile(insn : "+a"(ex_val));				\
+	asm volatile(KVM_FEP insn : "+a"(val));				\
+	__GUEST_ASSERT(val == ex_val, "Wanted 0x%lx for %s, got 0x%lx",	\
+		       ex_val, name, val);				\
+})
+
+/*
+ * Store to the last two bytes of a page whose next page isn't present.  The
+ * CPU doesn't fault, so the emulator must not access the next page either.
+ */
+#define guest_test_page_end(name, insn, p)				\
+({									\
+	u16 ex_val;							\
+	u8 vector;							\
+									\
+	WRITE_ONCE(*(p), 0xffff);					\
+	asm volatile(insn :: "a"(p) : "memory");			\
+	ex_val = READ_ONCE(*(p));					\
+									\
+	WRITE_ONCE(*(p), 0xffff);					\
+	vector = kvm_asm_safe_fep(insn, "a"(p));			\
+	barrier();							\
+	__GUEST_ASSERT(!vector, "Wanted no exception for %s, got %u",	\
+		       name, vector);					\
+	__GUEST_ASSERT(READ_ONCE(*(p)) == ex_val,			\
+		       "Wanted 0x%x for %s, got 0x%x",			\
+		       ex_val, name, READ_ONCE(*(p)));			\
+})
+
+#define guest_test(osz, p)						\
+do {									\
+	guest_test_mem(#osz " MOV_ES", osz MOV_ES_MEM);			\
+	guest_test_mem(#osz " SLDT", osz SLDT_MEM);			\
+	guest_test_mem(#osz " STR", osz STR_MEM);			\
+	guest_test_reg(#osz " MOV_ES", osz MOV_ES_REG);			\
+	guest_test_reg(#osz " SLDT", osz SLDT_REG);			\
+	guest_test_reg(#osz " STR", osz STR_REG);			\
+	guest_test_page_end(#osz " MOV_ES", osz MOV_ES_MEM, p);		\
+	guest_test_page_end(#osz " SLDT", osz SLDT_MEM, p);		\
+	guest_test_page_end(#osz " STR", osz STR_MEM, p);		\
+} while (0)
+
+static void guest_code(u16 *page_end)
+{
+	guest_test(OSZ16, page_end);
+	guest_test(OSZ32, page_end);
+	guest_test(OSZ64, page_end);
+	GUEST_DONE();
+}
+
+int main(int argc, char *argv[])
+{
+	struct kvm_vcpu *vcpu;
+	struct kvm_vm *vm;
+	struct ucall uc;
+	gva_t gva;
+
+	TEST_REQUIRE(is_forced_emulation_enabled);
+
+	vm = vm_create_with_one_vcpu(&vcpu, guest_code);
+
+	gva = vm_alloc_pages(vm, 2);
+	*vm_get_pte(vm, gva + PAGE_SIZE) &= ~PTE_PRESENT_MASK(&vm->mmu);
+	vcpu_args_set(vcpu, 1, gva + PAGE_SIZE - 2);
+
+	vcpu_run(vcpu);
+	switch (get_ucall(vcpu, &uc)) {
+	case UCALL_DONE:
+		break;
+	case UCALL_ABORT:
+		REPORT_GUEST_ASSERT(uc);
+		break;
+	default:
+		TEST_FAIL("Unexpected ucall: %lu", uc.cmd);
+	}
+
+	kvm_vm_free(vm);
+	return 0;
+}

-- 
2.55.0

