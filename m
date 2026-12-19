From: Charlie Jenkins <charjenkins@tesla.com>
Date: Fri, 18 Dec 2026 22:48:14 -0800
Subject: [PATCH v2] pstore: Avoid self-deadlock on nested dump
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-pstore_lock-v2-1-608659031835@tesla.com>
X-B4-Tracking: v=1; b=H4sIAK0oJmsC/22NQQ6CMBBFr0JmbU1bsaIr72GIgWGQKlLSwUZDe
 ncpbl2+5P33Z2DylhhO2QyegmXrhgX0JgPsquFGwjYLg5baKK0OYuTJebr2Dh9iRzk2VDS1lAa
 Wxeipte+1dil/zK/6TjilRDI6m+af9S6o5P0vByWUKPYGc2yP2rTqPBH31RbdE8oY4xca4usYu
 AAAAA==
X-Change-ID: 20261217-pstore_lock-3e4cde8db006
To: Kees Cook <kees@kernel.org>, Tony Luck <tony.luck@intel.com>, 
 "Guilherme G. Piccoli" <gpiccoli@igalia.com>, 
 Catalin Marinas <catalin.marinas@arm.com>
Cc: linux-kernel@vger.kernel.org, Charlie Jenkins <charjenkins@tesla.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797662906; l=3604;
 i=charjenkins@tesla.com; s=20261111; h=from:subject:message-id;
 bh=CKMku50W4nXFUQeXPH/fBlDwUDxZHJhm1iH5R7rivQg=;
 b=P8SEsp3XzrOBVSG0BRWG6td6xCsN/svnu8+LMIZqcZzw6rcObgvc2JyjuWCBlhYZRUsJ+SzVB
 H0wOWEg9aEwBNPRW4eYyn+WecCP5RoKn33o+QjE7Jm9aUVa7tdgHYEE
X-Developer-Key: i=charjenkins@tesla.com; a=ed25519;
 pk=UcHY2MxMlGrG4OWEpbHAPZ2iB7xhVAktL8U7+7y1MhU=
X-Endpoint-Received: by B4 Relay for charjenkins@tesla.com/20261111 with auth_id=1484
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pstore_dump() serializes access to the shared dump buffer with
psinfo->buf_lock. If the dump itself faults, die() is re-entered on the
same CPU which in turn lands at the pstore_dump() buf_lock with irqs
disabled. Always skip the dump if the lock is already held, instead of only
skipping in NMI, KMSG_DUMP_PANIC, or KMSG_DUMP_EMERG contexts to avoid this
nested dump deadlock.

Suggested-by: Kees Cook <kees@kernel.org>
Signed-off-by: Charlie Jenkins <charjenkins@tesla.com>
---
I had pstore_dump() fail during deflate. To have a rough reproducer, a
patch like the following can be used:

diff --git a/fs/pstore/platform.c b/fs/pstore/platform.c
index 0f832421e0ecc..18416725609d3 100644
--- a/fs/pstore/platform.c
+++ b/fs/pstore/platform.c
@@ -184,6 +184,8 @@ static int pstore_compress(const void *in, void *out,
 	};
 	int ret;
 
+	printk("Failing to compress");
+	*(volatile int *)NULL = 0;
 	if (!IS_ENABLED(CONFIG_PSTORE_COMPRESS))
 		return -EINVAL;

Then trigger an oops:

mount -t debugfs none /sys/kernel/debug
echo EXCEPTION > /sys/kernel/debug/provoke-crash/DIRECT

You should see the lkdtm print followed by the pstore oops followed by
"pstore: dump skipped in Oops path because of concurrent dump". Before this
patch it should deadlock. On an arm64 system requires [1].

[1] https://lore.kernel.org/all/179742541274.3074278.5556568025399535305.b4-ty@kernel.org/
---
Changes in v2:
- Drop raw_spin_lock_irqsave() in favor of always using
  !raw_spin_trylock_irqsave(). This causes concurrent dumps to always be
  skipped, but prevents deadlocks on other CPUs after one CPU oopses in
  pstore_dump() (Suggested by Kees)
- Link to v1: https://patch.msgid.link/20261217-pstore_lock-v1-1-856c4cf926f1@tesla.com
---
 fs/pstore/platform.c | 35 ++++-------------------------------
 1 file changed, 4 insertions(+), 31 deletions(-)

diff --git a/fs/pstore/platform.c b/fs/pstore/platform.c
index 1ad6e40f49529..15a7beab18fcb 100644
--- a/fs/pstore/platform.c
+++ b/fs/pstore/platform.c
@@ -147,29 +147,6 @@ static void pstore_timer_kick(void)
 	mod_timer(&pstore_timer, jiffies + msecs_to_jiffies(pstore_update_ms));
 }
 
-static bool pstore_cannot_block_path(enum kmsg_dump_reason reason)
-{
-	/*
-	 * In case of NMI path, pstore shouldn't be blocked
-	 * regardless of reason.
-	 */
-	if (in_nmi())
-		return true;
-
-	switch (reason) {
-	/* In panic case, other cpus are stopped by smp_send_stop(). */
-	case KMSG_DUMP_PANIC:
-	/*
-	 * Emergency restart shouldn't be blocked by spinning on
-	 * pstore_info::buf_lock.
-	 */
-	case KMSG_DUMP_EMERG:
-		return true;
-	default:
-		return false;
-	}
-}
-
 static int pstore_compress(const void *in, void *out,
 			   unsigned int inlen, unsigned int outlen)
 {
@@ -293,14 +270,10 @@ static void pstore_dump(struct kmsg_dumper *dumper,
 
 	why = kmsg_dump_reason_str(detail->reason);
 
-	if (pstore_cannot_block_path(detail->reason)) {
-		if (!raw_spin_trylock_irqsave(&psinfo->buf_lock, flags)) {
-			pr_err("dump skipped in %s path because of concurrent dump\n",
-					in_nmi() ? "NMI" : why);
-			return;
-		}
-	} else {
-		raw_spin_lock_irqsave(&psinfo->buf_lock, flags);
+	if (!raw_spin_trylock_irqsave(&psinfo->buf_lock, flags)) {
+		pr_err("dump skipped in %s path because of concurrent dump\n",
+				in_nmi() ? "NMI" : why);
+		return;
 	}
 
 	kmsg_dump_rewind(&iter);

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261217-pstore_lock-3e4cde8db006

Best regards,
--  
Charlie Jenkins <charjenkins@tesla.com>

