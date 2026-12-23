From: Jim Cromie <jim.cromie@gmail.com>
Subject: [PATCH 0/3] dyndbg: defensive RO-string cleanup and
 __dynamic_*_dbg() fast path
Date: Wed, 23 Dec 2026 15:26:11 -0700
Message-Id: <20261223-dd-rc0-v1-0-0d4179c6a38b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqAIBAF0KsMf52Qk2R4lWgROtVsKhQiEO8e9
 A7wKopklYJAFVkeLXqdCGQ7QjzWcxejCYHAPY+WeTApmRx74/w2Ou/sFH1ER7izbPr+0by09gG
 rVCjAWAAAAA==
X-Change-ID: 20261223-dd-rc0-47f647418c7c
To: Jason Baron <jbaron@akamai.com>, 
 Andrew Morton <akpm@linux-foundation.org>
Cc: linux-kernel@vger.kernel.org, Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798064782; l=1395;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=7ha3qdJcNS/n2z9ReLSo5yqtbjF0EA7u155eAUVi3vg=;
 b=o7Tst9KE3LvpjFWQ0Co+Rl/b8JwAzHONhtoPrV4l7qFN9ogu9jQqTnb08soOPCa/Njf2Amk3O
 knA6/m+tZ+/ABLswHcWCicoQKNp7lh+7httoMM56UKAYYMLQAan2u3I
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Three small follow-ups on top of akpm/mm-nonmm-unstable (following the
mod_ct fix and dynamic_debug_init() cleanup already queued there):

1. Pass a mutable stack buffer instead of the "+p" string literal to
   ddebug_exec_queries() in ddebug_dyndbg_param_cb().

2. Drop the unconditional 128-byte stack zero-initialization of the
   prefix buffer in __dynamic_*_dbg(); return "" from
   dynamic_emit_prefix() when no prefix flags are enabled and
   NUL-terminate buf[0] inside __dynamic_emit_prefix().

3. In __dynamic_pr_debug(), call vprintk_emit(0, LOGLEVEL_DEBUG, NULL,
   fmt, args) directly when no prefix flags are set, moving the prefix
   buffer and %pV printk() path into a static noinline
   __dynamic_pr_debug_prefix() helper so the 128-byte buffer stays off
   the fast-path stack frame.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
Jim Cromie (3):
      dyndbg: avoid passing RO string literal to ddebug_exec_queries()
      dyndbg: avoid 128-byte stack zero-init on every __dynamic_*_dbg()
      dyndbg: bypass %pV and prefix buffer in __dynamic_pr_debug() fast path

 lib/dynamic_debug.c | 40 +++++++++++++++++++++++++++-------------
 1 file changed, 27 insertions(+), 13 deletions(-)
---
base-commit: 0c0ff7e1ce2158e0c6597c22f964b62483d2ca0c
change-id: 20261223-dd-rc0-47f647418c7c

Best regards,
-- 
Jim Cromie <jim.cromie@gmail.com>

