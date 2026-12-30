From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:44:14 +0200
Subject: [PATCH v2] riscv: uaccess: only clear the tag bits for user
 accesses
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-20-v2-1-d8b020396058@akamai.com>
X-B4-Tracking: v=1; b=H4sIAL0YNWsC/zWNyw6CMBBFf4XM2pp2mtDqyv8wLAZaZDRQ0iLRk
 P67POLyJOeeu0DykX2Ca7FA9DMnDsMKeCqg6Wh4eMFuZUCJpUK0YhQohdZKytoYQulgVcfoW/7
 smXt1cHrXT99M23YzOk5TiN/9Z1ab909ejuSshBKWStdqKo1Be6MX9cTnJvRQ5Zx/V3AYRKsAA
 AA=
X-Change-ID: 20261228-p-20-33100b77a20d
To: Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 Jisheng Zhang <jszhang@kernel.org>, Cyril Bur <cyrilbur@tenstorrent.com>, 
 Samuel Holland <samuel.holland@sifive.com>, 
 =?utf-8?q?Cl=C3=A9ment_L=C3=A9ger?= <clement.leger@linux.dev>
Cc: Palmer Dabbelt <palmer@rivosinc.com>, linux-riscv@lists.infradead.org, 
 Arad Cohen <arcohen@akamai.com>, 
 Charlie Jenkins <thecharlesjenkins@gmail.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798641854; l=7639;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=5qJ4FM09wFcLlDT3KtlfSdbrqLXZNnYf5hJYKanfGLw=;
 b=ougsLH7oQeqHj5yzS/uo1lzO7zXuMjjAvosc+x+8SXjkMReFbxbP8d/ifaMyGnV42bcjKC8Pm
 TyJj+9MuZjdBUY2hwVKH33DLZtjoHXksmw/CPERzyibWUP0OFdxHl+o
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With the tagged address ABI, a user access can go to another address
than the one that was checked:

- user_access_begin() checks the pointer with access_ok(), which looks
  at untagged_addr(ptr), but arch_unsafe_get_user(),
  arch_unsafe_put_user(), unsafe_copy_to_user() and
  unsafe_copy_from_user() then access the raw pointer. As described in
  commit 405290be962b ("riscv: futex: untag the user pointer before the
  atomic access"), supervisor accesses are not pointer-masked, so with
  Sv57 and PMLEN=16 the tagged pointer can name a kernel address. These
  accessors are used by generic code such as strncpy_from_user() and
  put_cmsg() on pointers passed in by user space. Before commit
  19500c6dbc5c ("riscv: implement user_access_begin() and families"),
  the generic fallbacks used __get_user() and __put_user(), which untag
  the pointer.

- raw_copy_{to,from}_user(), __get_user(), __put_user() and clear_user()
  access untagged_addr(ptr), which is sign-extended. That is right for
  the pointer that was passed to access_ok(). But
  perf_ustack_task_size() only compares the user stack pointer with
  TASK_SIZE, and copy_from_user_nofault() calls __access_ok() with the
  raw pointer. With Sv57 and PMLEN=16, the sign extension can turn an
  address that passed such a check into a kernel address.

Add a helper that only clears the tag bits, and use it for all of these
accesses. For a pointer that passed access_ok() it gives the same
address as untagged_addr(), because the sign bit is 0. The unsafe
accessors must not use untagged_addr() either: rseq_update_user_cs()
only compares abort_ip with TASK_SIZE before it reads the signature.

In the unsafe get/put helpers the pointer is untagged into a local
variable, so the argument is evaluated only once. This also fixes
compat_get_bitmap() and compat_put_bitmap(), which pass umask++: without
CONFIG_HAVE_EFFICIENT_UNALIGNED_ACCESS, the pointer is incremented twice
today, so select() from a 32-bit program uses the wrong words of its
bitmaps.

Found with an AI-assisted code review (Claude Code) by reading the code,
not reproduced. The fix and this message were written with AI
assistance.

Fixes: 2e1743085887 ("riscv: Add support for the tagged address ABI")
Fixes: 19500c6dbc5c ("riscv: implement user_access_begin() and families")
Fixes: ca1a66cdd685 ("riscv: uaccess: do not do misaligned accesses in get/put_user()")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Please do not apply v1. It used untagged_addr() in the unsafe accessors
as well, so rseq_update_user_cs() could have read a kernel address.

Compile-tested only, not booted (riscv64 defconfig with
CONFIG_RISCV_ISA_SUPM=y and rv32_defconfig, files that use the
accessors). I have no system with pointer masking. A test would be very
welcome.

restore_user_shstk() also uses the raw pointer after access_ok(). That
is not changed here.

Changes in v2:
- only clear the tag bits instead of sign-extending the address
- do the same in the other user accessors
- describe the effect on 32-bit programs, which v1 fixed as well
- new subject and description
- Link to v1: https://patch.msgid.link/20261229-p-20-v1-1-8a6df3a67728@akamai.com
---
 arch/riscv/include/asm/uaccess.h | 40 ++++++++++++++++++++++++++++++----------
 1 file changed, 30 insertions(+), 10 deletions(-)

diff --git a/arch/riscv/include/asm/uaccess.h b/arch/riscv/include/asm/uaccess.h
index 5d4ec15584cf..6faf0725b0d8 100644
--- a/arch/riscv/include/asm/uaccess.h
+++ b/arch/riscv/include/asm/uaccess.h
@@ -40,8 +40,22 @@ static inline unsigned long __untagged_addr_remote(struct mm_struct *mm, unsigne
 })
 
 #define access_ok(addr, size) likely(__access_ok(untagged_addr(addr), size))
+
+/*
+ * Clear the tag bits of a user pointer for the access itself. This does not
+ * sign-extend like untagged_addr(), which can turn a user address that was
+ * not checked with access_ok() into a kernel address. For a pointer that
+ * passed access_ok() the result is the same.
+ */
+#define __uaccess_addr(ptr) ({							\
+	unsigned long __ua = (__force unsigned long)(ptr);			\
+	if (riscv_has_extension_unlikely(RISCV_ISA_EXT_SUPM))			\
+		__ua &= -1UL >> current->mm->context.pmlen;			\
+	(__force __typeof__(ptr))__ua;						\
+})
 #else
 #define untagged_addr(addr) (addr)
+#define __uaccess_addr(ptr) (ptr)
 #endif
 
 /*
@@ -245,7 +259,7 @@ __gu_failed:								\
  */
 #define __get_user(x, ptr)					\
 ({								\
-	const __typeof__(*(ptr)) __user *__gu_ptr = untagged_addr(ptr); \
+	const __typeof__(*(ptr)) __user *__gu_ptr = __uaccess_addr(ptr); \
 	long __gu_err = 0;					\
 	__typeof__(x) __gu_val;					\
 								\
@@ -376,7 +390,7 @@ err_label:							\
  */
 #define __put_user(x, ptr)					\
 ({								\
-	__typeof__(*(ptr)) __user *__gu_ptr = untagged_addr(ptr); \
+	__typeof__(*(ptr)) __user *__gu_ptr = __uaccess_addr(ptr); \
 	__typeof__(*__gu_ptr) __val = (x);			\
 	long __pu_err = 0;					\
 								\
@@ -423,13 +437,13 @@ unsigned long __must_check __asm_copy_from_user(void *to,
 static inline unsigned long
 raw_copy_from_user(void *to, const void __user *from, unsigned long n)
 {
-	return __asm_copy_from_user(to, untagged_addr(from), n);
+	return __asm_copy_from_user(to, __uaccess_addr(from), n);
 }
 
 static inline unsigned long
 raw_copy_to_user(void __user *to, const void *from, unsigned long n)
 {
-	return __asm_copy_to_user(untagged_addr(to), from, n);
+	return __asm_copy_to_user(__uaccess_addr(to), from, n);
 }
 
 extern long strncpy_from_user(char *dest, const char __user *src, long count);
@@ -444,7 +458,7 @@ unsigned long __must_check clear_user(void __user *to, unsigned long n)
 {
 	might_fault();
 	return access_ok(to, n) ?
-		__clear_user(untagged_addr(to), n) : n;
+		__clear_user(__uaccess_addr(to), n) : n;
 }
 
 #define arch_get_kernel_nofault(dst, src, type, err_label)			\
@@ -469,22 +483,28 @@ static inline void user_access_restore(unsigned long enabled) { }
 /*
  * We want the unsafe accessors to always be inlined and use
  * the error labels - thus the macro games.
+ *
+ * user_access_begin() only checks the untagged pointer, so clear the tag
+ * bits here as well.
  */
-#define arch_unsafe_put_user(x, ptr, label)				\
-	__put_user_nocheck(x, (ptr), label)
+#define arch_unsafe_put_user(x, ptr, label)	do {			\
+	__typeof__(*(ptr)) __user *__pu_uptr = __uaccess_addr(ptr);	\
+	__put_user_nocheck(x, __pu_uptr, label);			\
+} while (0)
 
 #define arch_unsafe_get_user(x, ptr, label)	do {			\
+	const __typeof__(*(ptr)) __user *__gu_uptr = __uaccess_addr(ptr); \
 	__inttype(*(ptr)) __gu_val;					\
-	__get_user_nocheck(__gu_val, (ptr), label);			\
+	__get_user_nocheck(__gu_val, __gu_uptr, label);			\
 	(x) = (__force __typeof__(*(ptr)))__gu_val;			\
 } while (0)
 
 #define unsafe_copy_to_user(_dst, _src, _len, label)			\
-	if (__asm_copy_to_user_sum_enabled(_dst, _src, _len))		\
+	if (__asm_copy_to_user_sum_enabled(__uaccess_addr(_dst), _src, _len)) \
 		goto label;
 
 #define unsafe_copy_from_user(_dst, _src, _len, label)			\
-	if (__asm_copy_from_user_sum_enabled(_dst, _src, _len))		\
+	if (__asm_copy_from_user_sum_enabled(_dst, __uaccess_addr(_src), _len)) \
 		goto label;
 
 #else /* CONFIG_MMU */

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-20-33100b77a20d

Best regards,
--  
Shahak Morag <smorag@akamai.com>

