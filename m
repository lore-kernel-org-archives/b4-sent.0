From: Jim Cromie <jim.cromie@gmail.com>
Subject: [PATCH v2 0/3] dyndbg: defensive RO-string cleanup and
 __dynamic_*_dbg() fast path
Date: Sun, 27 Dec 2026 13:23:43 -0700
Message-Id: <20261227-dd-rc0-v2-0-6bb93d685fe7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/2XMMQrDIBQA0Kt8/qxFjWjq1HuUDKma5EMTgxZpC
 d69NGvXN7wDS8wUCzo4MMdKhdKGDhQD9Mu4zZFTQAeohDJSqY6HwLMXXNvJaKtl761HBrjnONH
 7jO4DA1yovFL+nG+VP/0rquSCi6ClvXozdv3jNq8jPS8+rTi01r7TGNi7nAAAAA==
X-Change-ID: 20261223-dd-rc0-47f647418c7c
To: Jason Baron <jbaron@akamai.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Nathan Chancellor <nathan@kernel.org>, 
 Nick Desaulniers <ndesaulniers@google.com>, 
 Bill Wendling <morbo@google.com>, Justin Stitt <justinstitt@google.com>
Cc: Petr Mladek <pmladek@suse.com>, John Ogness <john.ogness@linutronix.de>, 
 Steven Rostedt <rostedt@goodmis.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Jason Wessel <jason.wessel@windriver.com>, 
 Daniel Thompson <danielt@kernel.org>, 
 Douglas Anderson <dianders@chromium.org>, printk@lists.linux.dev, 
 kgdb-bugreport@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 llvm@lists.linux.dev, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798403026; l=2527;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=Vg2re1a8zffAS8t9c2csbWsRsJm4tL0KWs/vn1u5Nyc=;
 b=GVeqytV0rjjWhgtwc8Hlwg9lWeWr1NpC78X1gNlSYHRyqt3265o8+RwWLlbkR3gy3nTbuDY4x
 6LigT6PGFS7Cr1tqW4AcEGY/v0AbaD9ODv5J3LLMFRYS4i1m7vrMb7Q
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Three small follow-ups on top of akpm/mm-nonmm-unstable (following the
mod_ct fix and dynamic_debug_init() cleanup already queued there):

1. Pass a mutable stack buffer instead of the "+p" string literal to
   ddebug_exec_queries() in ddebug_dyndbg_param_cb().

2. Move char buf[PREFIX_SIZE] out of the fast path into static noinline
   __dynamic_*_dbg_prefix() helpers for all four __dynamic_*_dbg()
   functions so CONFIG_INIT_STACK_ALL_ZERO=y no longer zero-initializes
   128 bytes on every enabled callsite.  Measured on x86_64:

     __dynamic_dev_dbg():     264 B -> 112 B (-152 B)
     __dynamic_netdev_dbg():  280 B -> 136 B (-144 B)

3. Bypass %pV in __dynamic_pr_debug() by calling vprintk_emit(0,
   LOGLEVEL_DEBUG, NULL, fmt, args) directly when no prefix flags are
   set (96 B -> 80 B on x86_64), guarded under CONFIG_KGDB_KDB so
   unprefixed pr_debug() calls still route through printk() ->
   vkdb_printf() when kdb is trapping printk.

Changes in v2:
- Rebase onto akpm/mm-nonmm-unstable (f25f1bf7666d); drop the mod_ct
  fix and dynamic_debug_init() cleanup already queued there.
- Patch 1/3: tighten commit message (remove inaccurate key=val and
  ddebug_parse_query() skip phrasing).
- Patch 2/3: move char buf[PREFIX_SIZE] into static noinline slow-path
  helpers for all four __dynamic_*_dbg() functions to eliminate the
  128-byte stack zero-init under CONFIG_INIT_STACK_ALL_ZERO=y (Sashiko
  v1 review); drop unused dynamic_emit_prefix(); add x86_64 frame sizes.
- Patch 3/3: add CONFIG_KGDB_KDB guard matching vprintk() so unprefixed
  pr_debug() calls do not bypass kdb printk trapping (Sashiko v1
  review); rebase onto updated Patch 2/3.
- Compile-checked with real Kconfig builds for CONFIG_KGDB_KDB=y +
  CONFIG_INFINIBAND=m (dd-kdb-ib) and CONFIG_NET=n +
  CONFIG_JUMP_LABEL=n (dd-nonet-nojl).
- Link to v1: https://lore.kernel.org/r/20261223-dd-rc0-v1-0-0d4179c6a38b@gmail.com

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
Jim Cromie (3):
      dyndbg: avoid passing RO string literal to ddebug_exec_queries()
      dyndbg: move prefix buffer into noinline slow path for __dynamic_*_dbg()
      dyndbg: bypass %pV in __dynamic_pr_debug() fast path

 lib/dynamic_debug.c | 132 ++++++++++++++++++++++++++++++++++++----------------
 1 file changed, 93 insertions(+), 39 deletions(-)
---
base-commit: f25f1bf7666d8caa94132a39f4d7508745176405
change-id: 20261223-dd-rc0-47f647418c7c

Best regards,
-- 
Jim Cromie <jim.cromie@gmail.com>

