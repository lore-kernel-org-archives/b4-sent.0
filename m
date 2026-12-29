From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:58:26 +0200
Subject: [PATCH] riscv: uaccess: untag the user pointer in the unsafe
 accessors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-20-v1-1-8a6df3a67728@akamai.com>
X-B4-Tracking: v=1; b=H4sIAHGuM2sC/yXM0QpAQBCF4VfRXNuaHYW8ilzYNRgXaAcpeXeLy
 6/+cy5QDsIKVXJB4ENUljnCpgn4sZ0HNtJFAyHllqg0qyE0WWYRXVG0hB3EdA3cy/nd1M1v3d3
 Efnu3cN8PaytBRmgAAAA=
X-Change-ID: 20261228-p-20-33100b77a20d
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 Jisheng Zhang <jszhang@kernel.org>, Cyril Bur <cyrilbur@tenstorrent.com>
Cc: Palmer Dabbelt <palmer@rivosinc.com>, linux-riscv@lists.infradead.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549105; l=3518;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=oJIFejjtlP9VKk4ljksawEkNCRZiye095av20gzEmxY=;
 b=JXr3Z8c5W/zyE/aADmkHOZN0x++EsaVD3NiQxz0UMvI1qHjyhY4IzduhjXHike6PqILyfRp6f
 QcflHMe181KBmRtmz1YkxCCzsoR2lEMQep8S4HK+uaC5oZRorN4cuVJ
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

user_access_begin() checks the pointer with access_ok(), which looks at
untagged_addr(ptr), but arch_unsafe_get_user(), arch_unsafe_put_user(),
unsafe_copy_to_user() and unsafe_copy_from_user() then access the raw
pointer. When the tagged address ABI is enabled, the checked and the
accessed address differ, and as described in commit 405290be962b
("riscv: futex: untag the user pointer before the atomic access"),
supervisor accesses are not pointer-masked, so with Sv57 and PMLEN=16
the tagged pointer can name a kernel address.

That commit fixed the futex helpers, but not these accessors, which are
used by generic code such as strncpy_from_user() and filldir64() on
pointers passed in by user space. Before commit 19500c6dbc5c ("riscv:
implement user_access_begin() and families"), the generic fallbacks used
__get_user() and __put_user(), which untag the pointer.

Untag the pointer in the unsafe accessors as well, like __get_user(),
__put_user() and raw_copy_{to,from}_user() do. In the get/put helpers
the pointer is untagged once into a local variable, so the argument is
also evaluated only once.

Found with an AI-assisted code review (Claude Code).
Compile-tested only: riscv64 defconfig with CONFIG_RISCV_ISA_SUPM=y
and rv32_defconfig build with W=1 and no new warnings. Not run, as no
hardware or emulator with pointer masking was available.

Fixes: 19500c6dbc5c ("riscv: implement user_access_begin() and families")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
 arch/riscv/include/asm/uaccess.h | 16 +++++++++++-----
 1 file changed, 11 insertions(+), 5 deletions(-)

diff --git a/arch/riscv/include/asm/uaccess.h b/arch/riscv/include/asm/uaccess.h
index 5d4ec15584cf..1f77cabd4d04 100644
--- a/arch/riscv/include/asm/uaccess.h
+++ b/arch/riscv/include/asm/uaccess.h
@@ -469,22 +469,28 @@ static inline void user_access_restore(unsigned long enabled) { }
 /*
  * We want the unsafe accessors to always be inlined and use
  * the error labels - thus the macro games.
+ *
+ * user_access_begin() only checks the untagged pointer, so untag it
+ * here as well, like __get_user() and __put_user() do.
  */
-#define arch_unsafe_put_user(x, ptr, label)				\
-	__put_user_nocheck(x, (ptr), label)
+#define arch_unsafe_put_user(x, ptr, label)	do {			\
+	__typeof__(*(ptr)) __user *__pu_uptr = untagged_addr(ptr);	\
+	__put_user_nocheck(x, __pu_uptr, label);			\
+} while (0)
 
 #define arch_unsafe_get_user(x, ptr, label)	do {			\
+	const __typeof__(*(ptr)) __user *__gu_uptr = untagged_addr(ptr); \
 	__inttype(*(ptr)) __gu_val;					\
-	__get_user_nocheck(__gu_val, (ptr), label);			\
+	__get_user_nocheck(__gu_val, __gu_uptr, label);			\
 	(x) = (__force __typeof__(*(ptr)))__gu_val;			\
 } while (0)
 
 #define unsafe_copy_to_user(_dst, _src, _len, label)			\
-	if (__asm_copy_to_user_sum_enabled(_dst, _src, _len))		\
+	if (__asm_copy_to_user_sum_enabled(untagged_addr(_dst), _src, _len)) \
 		goto label;
 
 #define unsafe_copy_from_user(_dst, _src, _len, label)			\
-	if (__asm_copy_from_user_sum_enabled(_dst, _src, _len))		\
+	if (__asm_copy_from_user_sum_enabled(_dst, untagged_addr(_src), _len)) \
 		goto label;
 
 #else /* CONFIG_MMU */

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-20-33100b77a20d

Best regards,
--  
Shahak Morag <smorag@akamai.com>

