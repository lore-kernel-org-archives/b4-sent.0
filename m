From: Charlie Jenkins <charjenkins@tesla.com>
Date: Thu, 17 Dec 2026 22:06:11 -0800
Subject: [PATCH] pstore: Avoid self-deadlock on nested dump
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-pstore_lock-v1-1-856c4cf926f1@tesla.com>
X-B4-Tracking: v=1; b=H4sIAFLNJGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nz3YLikvyi1Pic/ORsXeNUk+SUVIuUJAMDMyWgjoKi1LTMCrBp0bE
 QfnFpUlZqcgnICKXaWgA9uqJzbwAAAA==
X-Change-ID: 20261217-pstore_lock-3e4cde8db006
To: Kees Cook <kees@kernel.org>, Tony Luck <tony.luck@intel.com>, 
 "Guilherme G. Piccoli" <gpiccoli@igalia.com>, 
 Catalin Marinas <catalin.marinas@arm.com>
Cc: linux-kernel@vger.kernel.org, Charlie Jenkins <charjenkins@tesla.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797573991; l=3035;
 i=charjenkins@tesla.com; s=20261111; h=from:subject:message-id;
 bh=hvRBWo/2aPiA8pNkTcUDbPADJyHGjCc1dIKMQneayNA=;
 b=OffoxfB/QJGVH1VSxFOfOiJte44k74XSdyb8Wf5UQhOHdWQCF7yN8Qf+QlEfTt2BIO73VDGI7
 mGRzWe3r/h8CFZNLiSuCbDZ70vHVHZBPQm8Ac9+9UISRbN3S2/zwGEO
X-Developer-Key: i=charjenkins@tesla.com; a=ed25519;
 pk=UcHY2MxMlGrG4OWEpbHAPZ2iB7xhVAktL8U7+7y1MhU=
X-Endpoint-Received: by B4 Relay for charjenkins@tesla.com/20261111 with auth_id=1484
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pstore_dump() serializes access to the shared dump buffer with
psinfo->buf_lock.

If the dump itself faults, die() is re-entered on the same CPU which in
turn lands at the pstore_dump() buf_lock with irqs disabled. Abort the
pstore dump if the same CPU is already holding buf_lock to avoid this
nested psotre_dump() deadlock.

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

echo 1 > /proc/sys/kernel/panic_on_oops
mount -t debugfs none /sys/kernel/debug
echo EXCEPTION > /sys/kernel/debug/provoke-crash/DIRECT

You should see it succesfully dump and then do the reboot after this patch.
Before this patch it should deadlock. On an arm64 system requires [1].

[1] https://lore.kernel.org/all/179742541274.3074278.5556568025399535305.b4-ty@kernel.org/
---
 fs/pstore/platform.c | 18 ++++++++++++++++--
 1 file changed, 16 insertions(+), 2 deletions(-)

diff --git a/fs/pstore/platform.c b/fs/pstore/platform.c
index 1ad6e40f49529..0f832421e0ecc 100644
--- a/fs/pstore/platform.c
+++ b/fs/pstore/platform.c
@@ -53,6 +53,8 @@ static const char * const pstore_type_names[] = {
 	"powerpc-opal",
 };
 
+static int pstore_dump_cpu = -1;
+
 static int pstore_new_entry;
 
 static void pstore_timefunc(struct timer_list *);
@@ -290,18 +292,29 @@ static void pstore_dump(struct kmsg_dumper *dumper,
 	unsigned long	flags = 0;
 	int		saved_ret = 0;
 	int		ret;
+	int		cpu;
 
 	why = kmsg_dump_reason_str(detail->reason);
 
+	local_irq_save(flags);
+	cpu = smp_processor_id();
+
+	if (READ_ONCE(pstore_dump_cpu) == cpu) {
+		local_irq_restore(flags);
+		return;
+	}
+
 	if (pstore_cannot_block_path(detail->reason)) {
-		if (!raw_spin_trylock_irqsave(&psinfo->buf_lock, flags)) {
+		if (!raw_spin_trylock(&psinfo->buf_lock)) {
 			pr_err("dump skipped in %s path because of concurrent dump\n",
 					in_nmi() ? "NMI" : why);
+			local_irq_restore(flags);
 			return;
 		}
 	} else {
-		raw_spin_lock_irqsave(&psinfo->buf_lock, flags);
+		raw_spin_lock(&psinfo->buf_lock);
 	}
+	WRITE_ONCE(pstore_dump_cpu, cpu);
 
 	kmsg_dump_rewind(&iter);
 
@@ -371,6 +384,7 @@ static void pstore_dump(struct kmsg_dumper *dumper,
 		total += record.size;
 		part++;
 	}
+	WRITE_ONCE(pstore_dump_cpu, -1);
 	raw_spin_unlock_irqrestore(&psinfo->buf_lock, flags);
 
 	if (saved_ret) {

---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261217-pstore_lock-3e4cde8db006

Best regards,
--  
Charlie Jenkins <charjenkins@tesla.com>

