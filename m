From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 02:17:23 +0900
Subject: [PATCH 1/3] KVM: Don't treat guest reads as writes in the async
 #PF worker
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kvm-apf-read-faults-v1-1-6264215e2c1c@samsung.com>
References: <20261223-kvm-apf-read-faults-v1-0-6264215e2c1c@samsung.com>
In-Reply-To: <20261223-kvm-apf-read-faults-v1-0-6264215e2c1c@samsung.com>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Christian Borntraeger <borntraeger@linux.ibm.com>, 
 Janosch Frank <frankja@linux.ibm.com>, 
 Claudio Imbrenda <imbrenda@linux.ibm.com>
Cc: Steffen Eiden <seiden@linux.ibm.com>, 
 Andreas Grapentin <gra@linux.ibm.com>, Marc Zyngier <maz@kernel.org>, 
 David Hildenbrand <david@kernel.org>, Heiko Carstens <hca@linux.ibm.com>, 
 Vasily Gorbik <gor@linux.ibm.com>, 
 Alexander Gordeev <agordeev@linux.ibm.com>, 
 Sven Schnelle <svens@linux.ibm.com>, Thomas Gleixner <tglx@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Borislav Petkov <bp@alien8.de>, 
 Dave Hansen <dave.hansen@linux.intel.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, Shuah Khan <shuah@kernel.org>, 
 Nina Schoetterl-Glausch <nsg@linux.ibm.com>, 
 Douglas Freimuth <freimuth@linux.ibm.com>, 
 Marcelo Tosatti <mtosatti@redhat.com>, Avi Kivity <avi@redhat.com>, 
 Dominik Dingel <dingel@linux.vnet.ibm.com>, kvm@vger.kernel.org, 
 linux-s390@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Vivek Goyal <vgoyal@redhat.com>, 
 pdaejun@gmail.com, zyr_ms@outlook.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797959842; l=4292;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=PVJGhtWWSyHGALctZXAjkvwt1NdQ2gTYPV2QtcE9umI=;
 b=Tx9EiY2uHyug91hJuStEssq0nLBESP11jKKHnPNU6UgPpFd9HYJGDfwQtA6897v2RsfjPI0np
 +/VcDYrtrDiCkNswfWRWHk/4PhnIN+hJEIJr979CEW63UYbCgyWOH7K
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pass the access type of the guest fault to the async #PF worker. Use
FOLL_WRITE only if the guest is writing, as KVM's synchronous path does.
s390 keeps passing true for now.

With FOLL_WRITE, a guest read breaks CoW of a MAP_PRIVATE file mapping,
e.g. of a VM snapshot, and dirties the page of a MAP_SHARED one.

A guest write after such a read may now fault once more, as it already
does after a synchronous read.

Fixes: 612819c3c6e6 ("KVM: propagate fault r/w information to gup(), allow read-only memory")
Reported-by: zyr_ms@outlook.com
Link: https://bugzilla.kernel.org/show_bug.cgi?id=222414
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 arch/s390/kvm/s390/s390.c | 3 ++-
 arch/x86/kvm/mmu/mmu.c    | 3 ++-
 include/linux/kvm_host.h  | 4 +++-
 virt/kvm/async_pf.c       | 7 +++++--
 4 files changed, 12 insertions(+), 5 deletions(-)

diff --git a/arch/s390/kvm/s390/s390.c b/arch/s390/kvm/s390/s390.c
index 9900a1a1c148..f70c36c1e7d3 100644
--- a/arch/s390/kvm/s390/s390.c
+++ b/arch/s390/kvm/s390/s390.c
@@ -4518,7 +4518,8 @@ bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu)
 	if (read_guest_real(vcpu, vcpu->arch.pfault_token, &arch.pfault_token, 8))
 		return false;
 
-	return kvm_setup_async_pf(vcpu, current->thread.gmap_teid.addr * PAGE_SIZE, hva, &arch);
+	return kvm_setup_async_pf(vcpu, current->thread.gmap_teid.addr * PAGE_SIZE, hva,
+				  true, &arch);
 }
 
 static int vcpu_pre_run(struct kvm_vcpu *vcpu)
diff --git a/arch/x86/kvm/mmu/mmu.c b/arch/x86/kvm/mmu/mmu.c
index b122061b1fab..9dc94dd4ed18 100644
--- a/arch/x86/kvm/mmu/mmu.c
+++ b/arch/x86/kvm/mmu/mmu.c
@@ -4675,7 +4675,8 @@ static bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu,
 		arch.cr3 = kvm_mmu_get_guest_pgd(vcpu, vcpu->arch.mmu->w);
 
 	return kvm_setup_async_pf(vcpu, fault->addr,
-				  kvm_vcpu_gfn_to_hva(vcpu, fault->gfn), &arch);
+				  kvm_vcpu_gfn_to_hva(vcpu, fault->gfn),
+				  fault->write, &arch);
 }
 
 static void kvm_mmu_finish_page_fault(struct kvm_vcpu *vcpu,
diff --git a/include/linux/kvm_host.h b/include/linux/kvm_host.h
index fe300a22ab0f..5dcd2bf0b4ee 100644
--- a/include/linux/kvm_host.h
+++ b/include/linux/kvm_host.h
@@ -246,6 +246,7 @@ struct kvm_async_pf {
 	gpa_t cr2_or_gpa;
 	unsigned long addr;
 	struct kvm_arch_async_pf arch;
+	bool write;
 	bool   wakeup_all;
 	bool notpresent_injected;
 };
@@ -253,7 +254,8 @@ struct kvm_async_pf {
 void kvm_clear_async_pf_completion_queue(struct kvm_vcpu *vcpu);
 void kvm_check_async_pf_completion(struct kvm_vcpu *vcpu);
 bool kvm_setup_async_pf(struct kvm_vcpu *vcpu, gpa_t cr2_or_gpa,
-			unsigned long hva, struct kvm_arch_async_pf *arch);
+			unsigned long hva, bool write,
+			struct kvm_arch_async_pf *arch);
 int kvm_async_pf_wakeup_all(struct kvm_vcpu *vcpu);
 #endif
 
diff --git a/virt/kvm/async_pf.c b/virt/kvm/async_pf.c
index 6b3b6353cb9d..5faedac52e9c 100644
--- a/virt/kvm/async_pf.c
+++ b/virt/kvm/async_pf.c
@@ -52,6 +52,7 @@ static void async_pf_execute(struct work_struct *work)
 	struct kvm_vcpu *vcpu = apf->vcpu;
 	struct mm_struct *mm = vcpu->kvm->mm;
 	unsigned long addr = apf->addr;
+	unsigned int foll = apf->write ? FOLL_WRITE : 0;
 	gpa_t cr2_or_gpa = apf->cr2_or_gpa;
 	int locked = 1;
 	bool first;
@@ -67,7 +68,7 @@ static void async_pf_execute(struct work_struct *work)
 	 */
 	if (mmget_not_zero(mm)) {
 		mmap_read_lock(mm);
-		get_user_pages_remote(mm, addr, 1, FOLL_WRITE, NULL, &locked);
+		get_user_pages_remote(mm, addr, 1, foll, NULL, &locked);
 		if (locked)
 			mmap_read_unlock(mm);
 		mmput(mm);
@@ -180,7 +181,8 @@ void kvm_check_async_pf_completion(struct kvm_vcpu *vcpu)
  * success, 'false' on failure (page fault has to be handled synchronously).
  */
 bool kvm_setup_async_pf(struct kvm_vcpu *vcpu, gpa_t cr2_or_gpa,
-			unsigned long hva, struct kvm_arch_async_pf *arch)
+			unsigned long hva, bool write,
+			struct kvm_arch_async_pf *arch)
 {
 	struct kvm_async_pf *work;
 
@@ -203,6 +205,7 @@ bool kvm_setup_async_pf(struct kvm_vcpu *vcpu, gpa_t cr2_or_gpa,
 	work->vcpu = vcpu;
 	work->cr2_or_gpa = cr2_or_gpa;
 	work->addr = hva;
+	work->write = write;
 	work->arch = *arch;
 
 	INIT_WORK(&work->work, async_pf_execute);

-- 
2.43.0

