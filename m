From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Tue, 01 Dec 2026 02:29:42 +0400
Subject: [PATCH v3] slab: fix the kernel-doc of kmalloc_flex() on counter
 overflow
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-slab-doc-v3-1-e4c8ba976456@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NQQ7CIBQFr9KwlgYowdaV9zAu6OdjMdoaaIna9
 O5C3TTG5SRv5s0koHcYyKGYicfoghv6BNWuINDp/oLUmcREMKE4F5KGm26pGYDyupGgmTSMKZL
 mD4/WPdfU6fzlMLVXhDH7edG5MA7+tX5Fnnd/spFTThvLpbGAcg/18d6+J+1KDaVGkstRbN1m4
 4rkKqU0ahAWoPpxl2X5AMBUd9nxAAAA
X-Change-ID: 20261124-slab-doc-1894ca04d006
To: Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, 
 Vlastimil Babka <vbabka@kernel.org>, Harry Yoo <harry@kernel.org>, 
 Hao Li <hao.li@linux.dev>, Christoph Lameter <cl@gentwo.org>, 
 David Rientjes <rientjes@google.com>, 
 Roman Gushchin <roman.gushchin@linux.dev>
Cc: workflows@vger.kernel.org, linux-doc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 linux-mm@kvack.org, Manuel Ebner <manuelebnerli@mailbox.org>, 
 Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796077783; l=5017;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=Jrgj+eUt+w0IYW6f5GUHLG6XPaXv9nnJ1P3hHErAsJw=;
 b=wCDwuxwSAa6xehI69FDM0dBmXxJlphq4A/HKopau3faNvvHDX+GBuWAjMFsabOUpWr9R7s1cr
 KLRYqyhY8gLDKAs1TIPxIf8AIgisPSpoOlYhFPWuYhAuXyCbAMQbGo/
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit fa5c82f4d2bb ("slab.h: disable completely broken overflow handling
in flex allocations") removed the counter overflow check from
__alloc_flex(), but the kernel-doc and deprecated.rst still say that the
allocation fails if COUNT does not fit in the __counted_by() counter.

Update them to match the code. While at it, fix the Returns: line of
overflows_flex_counter_type(), where true and false are swapped, and
mark gfp and GFP_KERNEL in the same paragraph of deprecated.rst, as
Manuel Ebner proposed.

Fixes: fa5c82f4d2bb ("slab.h: disable completely broken overflow handling in flex allocations")
Link: https://lore.kernel.org/all/20260909141255.1367539-2-manuelebnerli@mailbox.org/
Reviewed-by: Manuel Ebner <manuelebnerli@mailbox.org>
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
Changes in v3:
- Mark gfp and GFP_KERNEL in deprecated.rst (Manuel Ebner)
- Add Reviewed-by from Manuel Ebner
- Link to v2: https://patch.msgid.link/20261129-slab-doc-v2-1-666aeac2fcc3@mbzuai.ac.ae

Changes in v2:
- Shorten the changelog and the comments (Harry Yoo)
- Rebase on slab/for-next
- Link to v1: https://patch.msgid.link/20261124-slab-doc-v1-1-9f14dfce47c8@mbzuai.ac.ae
---
 Documentation/process/deprecated.rst |  9 ++++-----
 include/linux/overflow.h             |  5 +++--
 include/linux/slab.h                 | 10 ++++------
 3 files changed, 11 insertions(+), 13 deletions(-)

diff --git a/Documentation/process/deprecated.rst b/Documentation/process/deprecated.rst
index 22a5e62c92ea..09c6e45210b8 100644
--- a/Documentation/process/deprecated.rst
+++ b/Documentation/process/deprecated.rst
@@ -404,8 +404,7 @@ become, respectively::
 	ptr = kmalloc_flex(*ptr, flex_member, count [, gfp] );
 	__auto_type ptr = kmalloc_obj(struct foo [, gfp] );
 
-The argument gfp is optional, the default value is GFP_KERNEL.
-If `ptr->flex_member` is annotated with __counted_by(), the allocation
-will automatically fail if `count` is larger than the maximum
-representable value that can be stored in the counter member associated
-with `flex_member`.
+The argument `gfp` is optional, the default value is `GFP_KERNEL`.
+If `ptr->flex_member` is annotated with __counted_by(), the caller must
+make sure that `count` fits in the counter member associated with
+`flex_member`.
diff --git a/include/linux/overflow.h b/include/linux/overflow.h
index d0f04436343e..2eb5490c2f2c 100644
--- a/include/linux/overflow.h
+++ b/include/linux/overflow.h
@@ -566,8 +566,9 @@ static __always_inline size_t __must_check size_sub(size_t minuend, size_t subtr
  * @FAM: Member name of the FAM within @TYPE.
  * @COUNT: Value to check against the __counted_by annotated @FAM's counter.
  *
- * Returns: true if @COUNT can be represented in the @FAM's counter. When
- * @FAM is not annotated with __counted_by(), always returns true.
+ * Returns: true if @COUNT cannot be represented in the @FAM's counter.
+ * When @FAM is not annotated with __counted_by(), @COUNT is checked
+ * against size_t.
  */
 #define overflows_flex_counter_type(TYPE, FAM, COUNT)		\
 	(overflows_type(COUNT, typeof_flex_counter(((TYPE *)NULL)->FAM)))
diff --git a/include/linux/slab.h b/include/linux/slab.h
index ad645967a3ee..5d67144c5a81 100644
--- a/include/linux/slab.h
+++ b/include/linux/slab.h
@@ -1092,9 +1092,8 @@ void *kmalloc_nolock(size_t size, gfp_t gfp_flags, int node);
  * @COUNT: how many @FAM elements to allocate space for.
  *
  * Returns: Newly allocated pointer to @TYPE with @COUNT-many trailing
- * @FAM elements, or NULL on failure or if @COUNT cannot be represented
- * by the member of @TYPE that counts the @FAM elements (annotated via
- * __counted_by()).
+ * @FAM elements, or NULL on failure. @COUNT is not checked against the
+ * type of the __counted_by() counter of @FAM.
  */
 #define __alloc_flex(KMALLOC, GFP, TYPE, FAM, COUNT)			\
 ({									\
@@ -1137,9 +1136,8 @@ void *kmalloc_nolock(size_t size, gfp_t gfp_flags, int node);
  * @...: optional GFP flags for the allocation (GFP_KERNEL when not specified).
  *
  * Returns: newly allocated pointer to @VAR_OR_TYPE on success, NULL on
- * failure. If @FAM has been annotated with __counted_by(), the allocation
- * will immediately fail if @COUNT is larger than what the type of the
- * struct's counter variable can represent.
+ * failure. If @FAM has been annotated with __counted_by(), the caller
+ * must make sure that @COUNT fits in the struct's counter variable.
  */
 #define kmalloc_flex(VAR_OR_TYPE, FAM, COUNT, ...) \
 	__alloc_flex(kmalloc, default_gfp(__VA_ARGS__), typeof(VAR_OR_TYPE), FAM, COUNT)

---
base-commit: 0b0985aeb9979c5fa5c3b872cecdf97ed4ed2b3e
change-id: 20261124-slab-doc-1894ca04d006

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

