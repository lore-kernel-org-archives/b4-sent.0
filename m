From: Kaan ILGIN <kaanbusiness03@protonmail.com>
Date: Sat, 12 Dec 2026 19:33:58 +0300
Subject: [PATCH] KVM: arm64: Fix kernel-doc name for
 kvm_pgtable_stage2_flush()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-fix-kvm-pgtable-kdoc-v1-1-567b4f57cc6a@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MywqAIBAAfyX23EJ6KOpXooOP1RZ7oSGB9O9Jx
 4GZKZAoMiWYmgKRMic+jwqibcCs6vCEbCuD7GQvpJDo+MGQd7z8rfRGGOxp0Grr3DAqbVQPNb0
 iVe/fzsv7fhDvcaNmAAAA
X-Change-ID: 20261212-fix-kvm-pgtable-kdoc-dbdff79abca6
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Gavin Shan <gshan@redhat.com>, 
 Quentin Perret <qperret@google.com>
Cc: linux-arm-kernel@lists.infradead.org, kvmarm@lists.linux.dev, 
 Kaan ILGIN <kaanbusiness03@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797093246; l=1635;
 i=kaanbusiness03@protonmail.com; s=20261212; h=from:subject:message-id;
 bh=MG5MYuCon4lX72Ryqiq5HAtpTcm2EjZhPHgmX3bcQvQ=;
 b=OvyvcRZr3nwDUdWy3d4ePQpzN6KhhHbMgteG4tGp314+jjJJ1Y6v8MxVv0l8XsLAAmhSG9ruZ
 1qkJ0yj+RSZAbHT5+mpGgtksyxRAw38wQO7DqOAXs1LYYd5TPRn8qUK
X-Developer-Key: i=kaanbusiness03@protonmail.com; a=ed25519;
 pk=NHMGNZtXSnIQvzAIImDOo6XPrVDzVfPJzAEqTXSSEt8=
X-Endpoint-Received: by B4 Relay for kaanbusiness03@protonmail.com/20261212 with auth_id=1856
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The kernel-doc comment for kvm_pgtable_stage2_flush() mistakenly uses
kvm_pgtable_stage2_flush_range(), causing a kernel-doc warning:

  arch/arm64/include/asm/kvm_pgtable.h:816 expecting prototype for
  kvm_pgtable_stage2_flush_range(). Prototype was for
  kvm_pgtable_stage2_flush() instead

Update the kernel-doc comment to match the function name.

Fixes: 93c66b40d728 ("KVM: arm64: Add support for stage-2 cache flushing in generic page-table")
Signed-off-by: Kaan ILGIN <kaanbusiness03@protonmail.com>
---
 arch/arm64/include/asm/kvm_pgtable.h | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/arch/arm64/include/asm/kvm_pgtable.h b/arch/arm64/include/asm/kvm_pgtable.h
index 6d6ed8596847..53c76e1fa487 100644
--- a/arch/arm64/include/asm/kvm_pgtable.h
+++ b/arch/arm64/include/asm/kvm_pgtable.h
@@ -802,9 +802,9 @@ int kvm_pgtable_stage2_relax_perms(struct kvm_pgtable *pgt, u64 addr,
 				   enum kvm_pgtable_walk_flags flags);
 
 /**
- * kvm_pgtable_stage2_flush_range() - Clean and invalidate data cache to Point
- * 				      of Coherency for guest stage-2 address
- *				      range.
+ * kvm_pgtable_stage2_flush() - Clean and invalidate data cache to Point
+ *				of Coherency for guest stage-2 address
+ *				range.
  * @pgt:	Page-table structure initialised by kvm_pgtable_stage2_init*().
  * @addr:	Intermediate physical address from which to flush.
  * @size:	Size of the range.

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261212-fix-kvm-pgtable-kdoc-dbdff79abca6

Best regards,
-- 
Kaan ILGIN <kaanbusiness03@protonmail.com>

