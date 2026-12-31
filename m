From: Peder Bergan <peder.bergan@gmail.com>
Date: Thu, 31 Dec 2026 15:52:03 +0100
Subject: [PATCH] futex: Avoid zeroing the wait vector in futex_waitv()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-perf-futex-waitv-init-once-v1-1-9b658028a727@gmail.com>
X-B4-Tracking: v=1; b=H4sIABNsNmsC/yXMQQ6CMBCF4auQWTvRTpWoVzEupmUq46KQtiAJ4
 e5SXf4vL98KWZJKhnuzQpJZsw5xD3NowPccX4La7Q10otaQNThKChimIgt+WMuMGrXgEL0gcUs
 d3y50tWfYgTFJ0OWHP57/zpN7iy9VrA/HWdAljr6vU7WNPdYVtu0LlcSWbJwAAAA=
X-Change-ID: 20261231-perf-futex-waitv-init-once-2a62da952834
To: Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>
Cc: Peter Zijlstra <peterz@infradead.org>, 
 Darren Hart <dvhart@infradead.org>, Davidlohr Bueso <dave@stgolabs.net>, 
 =?utf-8?q?Andr=C3=A9_Almeida?= <andrealmeid@igalia.com>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728727; l=1416;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=2XZY5vdSkAv0UpsKJlKN8hCXdSPBt+IM47R1tuTNUzQ=;
 b=Hsai0YZ5pPW/WYFpr0EKAp2KmEhRE5LAvG/QLYclK8rEFY1pGNkbPrWen41NR6MYvAz4ohKzo
 4L+dxWWfLhqBqePZYA+mwcnvy3/iukum2XKZ1Yuewf5t43c6K5ANbUB
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

futex_parse_waitv() initializes each queue and all fields the wait
uses. It checks __reserved in the user copy. A parse error frees
the vector without using it.

Use kmalloc_objs() to skip the redundant clear in futex_waitv().

I measured a mismatch on the first private futex across 12 pairs
of single-vCPU x86-64 KVM boots. Median paired time per call fell
by 13% for two entries and 9% for 128 entries. With init_on_alloc=1,
the allocator still clears the vector. Both median changes were
below 1% across ten pairs.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
 kernel/futex/syscalls.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/kernel/futex/syscalls.c b/kernel/futex/syscalls.c
index 2fa19d9d008de9..59f6a4356d2c51 100644
--- a/kernel/futex/syscalls.c
+++ b/kernel/futex/syscalls.c
@@ -336,7 +336,7 @@ SYSCALL_DEFINE5(futex_waitv, struct futex_waitv __user *, waiters,
 	if (timeout && (ret = futex2_setup_timeout(timeout, clockid, &to)))
 		return ret;
 
-	futexv = kzalloc_objs(*futexv, nr_futexes);
+	futexv = kmalloc_objs(*futexv, nr_futexes);
 	if (!futexv) {
 		ret = -ENOMEM;
 		goto destroy_timer;

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-perf-futex-waitv-init-once-2a62da952834

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

