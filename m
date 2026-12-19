From: Pavee Zheng <pavee.zheng@gmail.com>
Subject: [PATCH 0/2] tracing/user_events: Fix status UAF and payload
 validator bounds
Date: Sat, 19 Dec 2026 10:31:12 +0800
Message-Id: <20261219-fix-user-events-p0-v1-0-a79b9532b6e4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQ6CQAwFf4X0bBO2B5blV4wHxIeUw0q2QEwI/
 27V4yQzc5ChKIy66qCCXU1f2SFcKhqmPj/B+nAmqaUJEhKP+ubNI8aOvBovNUtMGFMbYy8Nebg
 UuPWbXm9/tu0+Y1i/JzrPDw3Zfa12AAAA
X-Change-ID: 20261219-fix-user-events-p0-279ef9877a26
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Beau Belgrave <beaub@linux.microsoft.com>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797647480; l=2712;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=LyeB0vbbJuPuVlo/ct7/Mdd5AGjrAhcqNfbtcvDWJzs=;
 b=a7sziBMxtDUSumHEAqPMMvH3Q8hyYY/XBnP/3GZABGWxE4+yjeB7L1N4Ujt7H8FF+2UpIqPuN
 uElRyIQ7YRDDiBgNzC3eANEiaO1nrUWuc4P0WyED+QOxSVIpKcwRtUD
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two bugs in kernel/trace/trace_events_user.c:

1. Hold event_mutex instead of group->reg_mutex in user_seq_show() to
   prevent a slab-use-after-free and hash-list corruption when reading
   user_events_status concurrently with delayed_destroy_user_event() or
   user_event_free().

2. Reject non-empty non-relative __data_loc fields with offsets below
   sizeof(struct trace_entry), and require size > 0 before dereferencing
   *(char *)(pos - 1) under VALIDATOR_ENSURE_NULL in
   user_event_validate(), fixing a 1-byte underflow read before the
   event buffer and size-0 null-termination validation bypasses.

These issues were identified and the patches drafted with an AI coding
assistant.

Verification (ARM64 QEMU TCG, -M virt -cpu cortex-a57 -smp 4 -m 2G,
gcc 12.2.0, KASAN_GENERIC + SLUB_DEBUG + PROVE_LOCKING + LOCKDEP):
- Compile: W=1 kernel/trace/trace_events_user.o passed with 0 warnings.
- Before fixes (bc0a931e0dbc / trace-v7.4-rc7):
  - Concurrent status reads vs non-persistent event teardown triggered
    BUG: KASAN: slab-use-after-free in user_seq_show+0x204/0x23c
    (allocated in user_event_parse_cmd(), freed in destroy_user_event()
    via delayed_destroy_user_event()).
  - Payload validator reproducer failed 5-6/13 cases across runs:
    ftrace and perf accepted size-0 dynamic char[] payloads and
    offset = sizeof(struct trace_entry) - 1, size = 1; perf with
    loc=(0,0) read the byte preceding perf_trace_buf[rctx] (returning
    Success on one run and -EFAULT on another).
- After fixes (with CONFIG_ADVISE_SYSCALLS=y):
  - Payload validator reproducer: 13/13 passed (empty binary __data_loc
    u32[] with loc=(0,0) remains accepted).
  - Status-read stress test (20s, 369,888 status reads, 13,184
    non-persistent register/unregister/close cycles): 0 KASAN reports,
    0 lockdep warnings.
  - tools/testing/selftests/user_events: ftrace_test 6/6, dyn_test 4/4,
    perf_test 2/2, abi_test 6/6.
- Not tested: x86_64 or full defconfig builds; concurrent
  user_event_free() deletion via dynamic_events was not directly hit by
  the stress test (dyn_del=0 in the reproducer script), though it shares
  the same destroy_user_event() / event_mutex locking path.

---
Pavee Zheng (2):
      tracing/user_events: Hold event_mutex in user_seq_show()
      tracing/user_events: Fix underflow and bounds checks in user_event_validate()

 kernel/trace/trace_events_user.c | 13 ++++++++-----
 1 file changed, 8 insertions(+), 5 deletions(-)
---
base-commit: bc0a931e0dbc577a668a14e7fa02e261e81bb42a
change-id: 20261219-fix-user-events-p0-279ef9877a26

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

