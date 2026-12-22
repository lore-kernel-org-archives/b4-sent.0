From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 0/3] KVM: Don't treat guest reads as writes in the async
 #PF worker
Date: Wed, 23 Dec 2026 02:17:22 +0900
Message-Id: <20261223-kvm-apf-read-faults-v1-0-6264215e2c1c@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKKwKmsC/x3MSwqAMAwA0atI1gZsFAWvIi6iphr80moRxLtbX
 L7FzANenIqHOnnASVCv+xZh0gT6ibdRUIdooIxKQ5TjHFbkw6ITHtDytZweczKF5b6irOggloc
 Tq/d/bdr3/QDIDA+mZQAAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797959842; l=1973;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=74AkirYiJr/alWK5HbBioe5OKiyEq1d87MwTq50l9og=;
 b=Wg+qYaBxSqbMgJ/Z8kVssp7hFbep+ivgZAQqrSPL7rstkzShJQxEbD54ff7OC52zPGxxvEG44
 XJ12/1mzCZTBPxdthyXQfLyEb8vyN20o/wDyd2JnN+I91Jp1J9q8OUd
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Make KVM's async #PF worker use the access type of the guest fault, on
x86 (patch 1) and s390 (patch 2). Patch 3 is a regression test for
patch 1.

Tested on AMD, nested, with NPT enabled and disabled: the new test, the
reporter's program, all x86 KVM selftests and KVM-unit-tests. The same
tests fail as on v7.4-rc5: x86/fix_hypercall_test,
x86/svm_nested_efer_test, svm_pause_filter and, with NPT disabled,
x86/hyperv_tlb_flush [1]. On bare metal, fix_hypercall_test passes and
svm_pause_filter fails too.

Patch 2 is only compile tested, so a run on s390 would be welcome. With
pfault on, guest reads of a cold MAP_PRIVATE file mapping should no
longer add Anonymous memory to the VMM.

Vivek Goyal posted the same idea for x86 in 2020 [2].

[1] https://lore.kernel.org/kvm/bb63796e-37ad-4c88-a4cb-198bd6da65e3@redhat.com
[2] https://lore.kernel.org/kvm/20200616214847.24482-4-vgoyal@redhat.com

---
Daejun Park (3):
      KVM: Don't treat guest reads as writes in the async #PF worker
      KVM: s390: Don't treat guest reads as writes in the async #PF worker
      KVM: selftests: Verify the access type of faults handled by async #PF

 arch/s390/kvm/arm64/arm.h                          |   2 +-
 arch/s390/kvm/gmap/faultin.c                       |   4 +-
 arch/s390/kvm/s390/s390.c                          |   5 +-
 arch/s390/kvm/s390/s390.h                          |   2 +-
 arch/x86/kvm/mmu/mmu.c                             |   3 +-
 include/linux/kvm_host.h                           |   4 +-
 tools/testing/selftests/kvm/Makefile.kvm           |   1 +
 .../selftests/kvm/x86/async_pf_access_test.c       | 112 +++++++++++++++++++++
 virt/kvm/async_pf.c                                |   7 +-
 9 files changed, 130 insertions(+), 10 deletions(-)
---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261223-kvm-apf-read-faults-3214fac7204b

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

