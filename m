From: Egor Demkin <proshkapro25@gmail.com>
Subject: [PATCH 0/2] unwind: Fix work->bit handling and return truncation
 in deferred unwinding
Date: Sun, 27 Dec 2026 17:51:36 +0300
Message-Id: <20261227-fix-unwind-deferred-bit-handling-v1-0-5b39ef9cb7c7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWNQQrCQAxFr1KyNuBE64hXkS7aJq0RiZJpVSi9u
 1GXD95/f4EirlLgVC3g8tSidwtImwr6S2ujoHIw0JYOiSjjoG+c7aXGyDKIuzB2OmHIfFMbsc6
 UWql3+yNliMzDJTa/i3Pz5zJ3V+mnbxfW9QNzUQHRhAAAAA==
X-Change-ID: 20261227-fix-unwind-deferred-bit-handling-5721ae534827
To: Josh Poimboeuf <jpoimboe@kernel.org>, 
 Steven Rostedt <rostedt@goodmis.org>
Cc: linux-kernel@vger.kernel.org, Egor Demkin <proshkapro25@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798383098; l=1625;
 i=proshkapro25@gmail.com; s=default; h=from:subject:message-id;
 bh=jUL3byfb5X+VI6BFY6EkDbu2NNtjSLEU+7Xq761zj3c=;
 b=7mNj45BhdCgGjcqDH5pAbKGKyh2kfZ1EPILOdYvRz1IOq8Su5dtMy9G8fYjrMITLFcOwTAyBa
 iptlxkdzCg9C8iQbZH8SqEbPZEwGf09suDM6EtA830EfC6qjxGdvMk3
X-Developer-Key: i=proshkapro25@gmail.com; a=ed25519;
 pk=lPvmeHvlHeXJlyelj/bUyf9EGXhEGGv1OIf1eEnVyME=
X-Endpoint-Received: by B4 Relay for proshkapro25@gmail.com/default with auth_id=2012
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes two bugs in kernel/unwind/deferred.c
against commit a79543c10b20:

1. Cancelled unwind_work entries (work->bit == -1) are mishandled in
   unwind_deferred_request() (unsigned `bit < 0` check optimized away),
   process_unwind_deferred() (concurrent test_bit(-1, &bits) and
   re-read BIT(work->bit) under SRCU), and unwind_deferred_cancel()
   (unlocked read and missing bit < 0 guard before BIT(bit)).
2. unwind_deferred_request() returns `old & bit` (unsigned long) as
   `int`, which returns INT_MIN for bit 31 and truncates to 0 for
   bits >= 32 on 64-bit architectures instead of returning 0 or 1.

Testing & Tooling Disclosure (Documentation/process/generated-content.rst):
- Initial detection was performed with a Python static pattern scan
  (unsigned `< 0` comparisons), followed by AI-assisted code review
  and patch drafting (Gemini).
- Verified with x86_64 defconfig + CONFIG_UNWIND_USER=y build
  (`make W=1 kernel/unwind/deferred.o`, 0 warnings),
  `scripts/checkpatch.pl --strict`, and `llvm-objdump -d` before/after
  inspection.
- Not runtime-tested in a booted kernel or with a reproducer.

---
Egor Demkin (2):
      unwind: Fix negative work->bit handling in deferred unwinding
      unwind: Fix return value truncation in unwind_deferred_request()

 kernel/unwind/deferred.c | 25 ++++++++++++++-----------
 1 file changed, 14 insertions(+), 11 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-fix-unwind-deferred-bit-handling-5721ae534827

Best regards,
--  
Egor Demkin <proshkapro25@gmail.com>

