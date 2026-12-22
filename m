From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 02:17:24 +0900
Subject: [PATCH 2/3] KVM: s390: Don't treat guest reads as writes in the
 async #PF worker
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kvm-apf-read-faults-v1-2-6264215e2c1c@samsung.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797959842; l=3469;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=MzxIJcBSoBJnnWj9xehIJEG1p/do/vQJzg+Ypdh6g5I=;
 b=LsSBwWENgdtkHugR13BIr2i31VRo6e59FR3oLM60bxNPXadw9GQLml8YBHQcxgQnRopzmJUMj
 Zn6EABr0pOjCEavP8W/ABFJ/ZFpLtlxAAdFKfViLmsPVG5bhGHQbfnJ
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pass the access type of the guest fault to the async #PF worker. The
worker still uses FOLL_WRITE for every fault of an s390 guest, so a guest
read can break CoW or dirty a page of a file mapping.

If KVM resolves the same fault synchronously, e.g. with pfault off, the
read is already only a read fault in the host.

Fixes: 3c038e6be0e2 ("KVM: async_pf: Async page fault support on s390")
Reported-by: zyr_ms@outlook.com
Closes: https://bugzilla.kernel.org/show_bug.cgi?id=222414
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 arch/s390/kvm/arm64/arm.h    | 2 +-
 arch/s390/kvm/gmap/faultin.c | 4 ++--
 arch/s390/kvm/s390/s390.c    | 4 ++--
 arch/s390/kvm/s390/s390.h    | 2 +-
 4 files changed, 6 insertions(+), 6 deletions(-)

diff --git a/arch/s390/kvm/arm64/arm.h b/arch/s390/kvm/arm64/arm.h
index 760230685ca1..b45effde69d4 100644
--- a/arch/s390/kvm/arm64/arm.h
+++ b/arch/s390/kvm/arm64/arm.h
@@ -40,7 +40,7 @@ static __always_inline int kvm_s390_is_migration_mode(struct kvm *kvm)
 	return false;
 }
 
-static __always_inline bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu)
+static __always_inline bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu, bool write)
 {
 	return false;
 }
diff --git a/arch/s390/kvm/gmap/faultin.c b/arch/s390/kvm/gmap/faultin.c
index 2e93bd563d5c..6c826d6776e2 100644
--- a/arch/s390/kvm/gmap/faultin.c
+++ b/arch/s390/kvm/gmap/faultin.c
@@ -16,7 +16,7 @@
 #include "s390.h"
 #endif
 
-bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu);
+bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu, bool write);
 #define CREATE_TRACE_POINTS
 #include "trace_gmap.h"
 
@@ -86,7 +86,7 @@ int kvm_s390_faultin_gfn(struct kvm_vcpu *vcpu, struct kvm *kvm, struct guest_fa
 			if (unlikely(!vcpu))
 				return -EINVAL;
 			trace_kvm_s390_major_guest_pfault(vcpu);
-			if (kvm_arch_setup_async_pf(vcpu))
+			if (kvm_arch_setup_async_pf(vcpu, foll & FOLL_WRITE))
 				return 0;
 			vcpu->stat.pfault_sync++;
 			/* Could not setup async pfault, try again synchronously. */
diff --git a/arch/s390/kvm/s390/s390.c b/arch/s390/kvm/s390/s390.c
index f70c36c1e7d3..6d15325b78f7 100644
--- a/arch/s390/kvm/s390/s390.c
+++ b/arch/s390/kvm/s390/s390.c
@@ -4495,7 +4495,7 @@ bool kvm_arch_can_dequeue_async_page_present(struct kvm_vcpu *vcpu)
 	return true;
 }
 
-bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu)
+bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu, bool write)
 {
 	hva_t hva;
 	struct kvm_arch_async_pf arch;
@@ -4519,7 +4519,7 @@ bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu)
 		return false;
 
 	return kvm_setup_async_pf(vcpu, current->thread.gmap_teid.addr * PAGE_SIZE, hva,
-				  true, &arch);
+				  write, &arch);
 }
 
 static int vcpu_pre_run(struct kvm_vcpu *vcpu)
diff --git a/arch/s390/kvm/s390/s390.h b/arch/s390/kvm/s390/s390.h
index 9ed1af5583e3..47480ccdbbe2 100644
--- a/arch/s390/kvm/s390/s390.h
+++ b/arch/s390/kvm/s390/s390.h
@@ -472,7 +472,7 @@ int kvm_s390_cpus_from_pv(struct kvm *kvm, u16 *rc, u16 *rrc);
 int __kvm_s390_mprotect_many(struct gmap *gmap, gpa_t gpa, u8 npages, unsigned int prot,
 			     unsigned long bits);
 
-bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu);
+bool kvm_arch_setup_async_pf(struct kvm_vcpu *vcpu, bool write);
 void kvm_s390_update_cmma_dirty(struct kvm *kvm, const struct kvm_memory_slot *old);
 int kvm_s390_vm_stop_migration(struct kvm *kvm);
 

-- 
2.43.0

