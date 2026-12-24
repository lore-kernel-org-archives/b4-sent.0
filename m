From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Thu, 24 Dec 2026 19:50:55 +0200
Subject: [PATCH 3/3] KVM: selftests: Test SMM in VMX operation without a
 current VMCS
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-kvm-nvmx-smm-vmxon-v1-3-4be7f5c5a435@ahmedabdelfattah.dev>
References: <20261224-kvm-nvmx-smm-vmxon-v1-0-4be7f5c5a435@ahmedabdelfattah.dev>
In-Reply-To: <20261224-kvm-nvmx-smm-vmxon-v1-0-4be7f5c5a435@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Vitaly Kuznetsov <vkuznets@redhat.com>, 
 Jim Mattson <jmattson@google.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798134655; l=3506;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=XElG5j51i/F/0MbFUeP0cbRrP+AMKt8u7BGV0ObslYs=;
 b=LFPkgM2pmzdv8XHEZqk6x4I85vf2hSuap5yFc/Ftpt+BcwcvGe5PWv4Qsn5o79ptJU+iEVlQQ
 U5elm3Iam80D9s4k3Sj99+VNfmqQ72KtS5AMSQSkRulD4Bka3Y8OdXQ
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a stage to smm_test that enters SMM after VMXON but before a VMCS is
loaded, and make the SMI handler write CR4 after the host has saved and
restored the vCPU in SMM.  If KVM restores the vCPU in VMX operation while
in SMM, the CR4 write gets #GP, and the vCPU shuts down, as KVM enters SMM
with an empty IDT.

On SVM, the new stage enters SMM after enabling SVM but before VMRUN.

Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 tools/testing/selftests/kvm/x86/smm_test.c | 36 +++++++++++++++++++++---------
 1 file changed, 25 insertions(+), 11 deletions(-)

diff --git a/tools/testing/selftests/kvm/x86/smm_test.c b/tools/testing/selftests/kvm/x86/smm_test.c
index 377df09e582a..bd3f012f621a 100644
--- a/tools/testing/selftests/kvm/x86/smm_test.c
+++ b/tools/testing/selftests/kvm/x86/smm_test.c
@@ -29,11 +29,16 @@
  * This is compiled as normal 64-bit code, however, SMI handler is executed
  * in real-address mode. To stay simple we're limiting ourselves to a mode
  * independent subset of asm here.
- * SMI handler always report back fixed stage SMRAM_STAGE.
+ * SMI handler always report back fixed stage SMRAM_STAGE.  The host saves
+ * and restores the vCPU at that point, i.e. while it is in SMM.  The handler
+ * then writes CR4, which KVM intercepts and which faults if KVM wrongly put
+ * the vCPU in VMX operation, as CR4.VMXE is clear in SMM.
  */
 u8 smi_handler[] = {
 	0xb0, SMRAM_STAGE,    /* mov $SMRAM_STAGE, %al */
 	0xe4, SYNC_PORT,      /* in $SYNC_PORT, %al */
+	0x66, 0xb8, 0x20, 0x00, 0x00, 0x00, /* mov $X86_CR4_PAE, %eax */
+	0x0f, 0x22, 0xe0,     /* mov %eax, %cr4 */
 	0x0f, 0xaa,           /* rsm */
 };
 
@@ -51,9 +56,9 @@ static void self_smi(void)
 
 static void l2_guest_code(void)
 {
-	sync_with_host(8);
+	sync_with_host(11);
 
-	sync_with_host(10);
+	sync_with_host(13);
 
 	vmcall();
 }
@@ -75,19 +80,28 @@ static void guest_code(void *arg)
 	sync_with_host(4);
 
 	if (arg) {
-		if (this_cpu_has(X86_FEATURE_SVM)) {
+		if (this_cpu_has(X86_FEATURE_SVM))
 			generic_svm_setup(svm, l2_guest_code);
-		} else {
+		else
 			prepare_for_vmx_operation(vmx_pages);
+
+		/* On VMX, enter SMM in VMX operation, with no current VMCS. */
+		sync_with_host(5);
+
+		self_smi();
+
+		sync_with_host(7);
+
+		if (!this_cpu_has(X86_FEATURE_SVM)) {
 			load_vmcs(vmx_pages);
 			prepare_vmcs(vmx_pages, l2_guest_code);
 		}
 
-		sync_with_host(5);
+		sync_with_host(8);
 
 		self_smi();
 
-		sync_with_host(7);
+		sync_with_host(10);
 
 		if (this_cpu_has(X86_FEATURE_SVM)) {
 			run_guest(svm->vmcb, svm->vmcb_gpa);
@@ -97,8 +111,8 @@ static void guest_code(void *arg)
 			vmresume();
 		}
 
-		/* Stages 8-11 are eaten by SMM (SMRAM_STAGE reported instead) */
-		sync_with_host(12);
+		/* Stages 11-14 are eaten by SMM (SMRAM_STAGE reported instead) */
+		sync_with_host(15);
 	}
 
 	sync_with_host(DONE);
@@ -154,7 +168,7 @@ int main(int argc, char *argv[])
 		 * Enter SMM during L2 execution and check that we correctly
 		 * return from it. Do not perform save/restore while in SMM yet.
 		 */
-		if (stage == 8) {
+		if (stage == 11) {
 			inject_smi(vcpu);
 			continue;
 		}
@@ -163,7 +177,7 @@ int main(int argc, char *argv[])
 		 * Perform save/restore while the guest is in SMM triggered
 		 * during L2 execution.
 		 */
-		if (stage == 10)
+		if (stage == 13)
 			inject_smi(vcpu);
 
 		state = vcpu_save_state(vcpu);

-- 
2.55.0

