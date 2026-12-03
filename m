From: Yashvardhan Saraf <bobmcd@tuta.io>
Date: Thu, 03 Dec 2026 19:42:39 +0530
Subject: [PATCH v2] devres: fix kernel-doc of the variadic
 devm_kmalloc_obj*() macros
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-fix-h3-devres-kmalloc-obj-doc-v2-1-af447f976374@tuta.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/42OQQ6CMBBFr0K6dgxTRNCV9zAsWjqVIlDTlkZDu
 LsFL+Dq5yV/3vyFeXKGPLtmC3MUjTd2SsAPGWs7MT0IjErMeM7PyPMCtHlDV4Ci6MjDcxTDYFu
 wsgeVUvJK67KWssYTS46Xo3Sw++/Nj/0se2rDJt0anfHBus8+IOLW+/dXRECoxIWKEmtEpW9hD
 uJoLGvWdf0CmhLuSNoAAAA=
X-Change-ID: 20261203-fix-h3-devres-kmalloc-obj-doc-b27ff58bb814
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 "Rafael J. Wysocki" <rafael@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Johan Hovold <johan@kernel.org>
Cc: Randy Dunlap <rdunlap@infradead.org>, driver-core@lists.linux.dev, 
 Yashvardhan Saraf <bobmcd@tuta.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796307159; l=3641;
 i=bobmcd@tuta.io; s=bobkernel; h=from:subject:message-id;
 bh=HE24l4vmvGxRXk0wBZolHDVA6R3/Os4UVurYwzVmpvs=;
 b=8yLlQaW/hMeBqhhA2XkejOvvd09KDAkkUzLYPDiTO21iHKll7WNozDhfrdEFAOc9hlfDxiNc2
 o3FCmE+BUuADAwrblVI8v7nr9CYKEnuvpTfz2QjLT8zi3q4zYb12ThT
X-Developer-Key: i=bobmcd@tuta.io; a=ed25519;
 pk=1I3MOmmgXLU7ne0uZsAkBoECke8R/Utq8jOgu673kT8=
X-Endpoint-Received: by B4 Relay for bobmcd@tuta.io/bobkernel with auth_id=1726
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

devm_kmalloc_obj(), devm_kmalloc_objs() and devm_kmalloc_flex() take
their optional GFP flags through a variadic "..." parameter, but their
kernel-doc comments document it as "@GFP". scripts/kernel-doc therefore
warns:

  Excess function parameter 'GFP' description in 'devm_kmalloc_obj'
  Excess function parameter 'GFP' description in 'devm_kmalloc_objs'
  Excess function parameter 'GFP' description in 'devm_kmalloc_flex'

and the optional argument is missing from the generated documentation.
Use "@...:" as include/linux/slab.h already does for kmalloc_obj() and
friends.

Documentation only, no functional change.

This issue was found with scripts/kernel-doc by an AI coding assistant
(Claude Opus 5.5), which also drafted this patch. It has been checked
with scripts/kernel-doc -none -Wall (the three warnings are gone), and
drivers/base/devres.o, which includes the header, was compile-tested
with W=1 and smatch on x86_64 allmodconfig without new warnings. Not
runtime-tested (documentation-only change).

Fixes: 29a86e8818a8 ("devres: Provide kmalloc_obj*-style API for devm_kmalloc")
Acked-by: Randy Dunlap <rdunlap@infradead.org>
Tested-by: Randy Dunlap <rdunlap@infradead.org>
Signed-off-by: Yashvardhan Saraf <bobmcd@tuta.io>
---
Changes in v2:
- Use my full name in the Signed-off-by line (Randy).
- Add Randy's Acked-by and Tested-by. No code change.
- Link to v1: https://patch.msgid.link/20261203-fix-h3-devres-kmalloc-obj-doc-v1-1-7a9e351811df@tuta.io
---
 include/linux/device/devres.h | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/include/linux/device/devres.h b/include/linux/device/devres.h
index 7656c9ecd4da..a17077e07590 100644
--- a/include/linux/device/devres.h
+++ b/include/linux/device/devres.h
@@ -87,7 +87,7 @@ static inline void *devm_kcalloc(struct device *dev, size_t n, size_t size, gfp_
  * devm_kmalloc_obj - Device-managed allocation of a single typed object
  * @DEV: Device to scope the allocation lifetime to.
  * @VAR_OR_TYPE: Variable or type to allocate.
- * @GFP: Optional GFP flags (defaults to %GFP_KERNEL).
+ * @...: Optional GFP flags (defaults to %GFP_KERNEL).
  *
  * Device-managed counterpart of kmalloc_obj(): the allocation is sized from
  * @VAR_OR_TYPE and returned as a pointer to that type, not void *.
@@ -104,7 +104,7 @@ static inline void *devm_kcalloc(struct device *dev, size_t n, size_t size, gfp_
  * @DEV: Device to scope the allocation lifetime to.
  * @VAR_OR_TYPE: Variable or type to allocate an array of.
  * @COUNT: How many elements in the array.
- * @GFP: Optional GFP flags (defaults to %GFP_KERNEL).
+ * @...: Optional GFP flags (defaults to %GFP_KERNEL).
  *
  * Returns: newly allocated pointer to an array of @VAR_OR_TYPE on success, or
  * NULL on failure (including when the total size overflows).
@@ -144,7 +144,7 @@ static inline void *devm_kcalloc(struct device *dev, size_t n, size_t size, gfp_
  * @VAR_OR_TYPE: Variable or type to allocate (with its flexible array).
  * @FAM: The name of the flexible array member of the structure.
  * @COUNT: How many flexible array member elements to allocate.
- * @GFP: Optional GFP flags (defaults to %GFP_KERNEL).
+ * @...: Optional GFP flags (defaults to %GFP_KERNEL).
  *
  * Returns: newly allocated pointer to @VAR_OR_TYPE on success, or NULL on
  * failure. If @FAM has been annotated with __counted_by(), its counter is set

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-fix-h3-devres-kmalloc-obj-doc-b27ff58bb814

Best regards,
--  
Yashvardhan Saraf <bobmcd@tuta.io>

