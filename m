From: Zhengyi Zhang <zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp>
Subject: [PATCH 0/2] uprobes/x86: Emulate ENDBR as NOP
Date: Sun, 13 Dec 2026 08:02:18 +0900
Message-Id: <20261213-uprobe-endbr-v1-0-fc7927b91c41@s.mail.nagoya-u.ac.jp>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAHrSHWsC/x3MQQqAIBBA0avIrBNyLKGuEi0yx5qNxUgRSHdPW
 r7F/wUyCVOGURUQujnzkSpMo2Ddl7SR5lAN2KIzaKy+Tjk8aUrBi3ZoMWJHbT84qMkpFPn5d9P
 8vh+SeUaxXgAAAA==
X-Change-ID: 20261213-uprobe-endbr-6232f24e0596
To: Masami Hiramatsu <mhiramat@kernel.org>, Oleg Nesterov <oleg@redhat.com>, 
 Peter Zijlstra <peterz@infradead.org>, Thomas Gleixner <tglx@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Borislav Petkov <bp@alien8.de>, 
 Dave Hansen <dave.hansen@linux.intel.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 bpf@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Zhengyi Zhang <zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797116544; l=2763;
 i=zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp; s=20261213;
 h=from:subject:message-id; bh=N4gczWNk5Q+nqHrUNR++UoCWPvYf1y8Ex6PZZtmV3yA=;
 b=k0EbxrntsYAR7yAo9SdBD3v936UUOoLlaSHpMb73qztuUFwt9HHc6etiRnFlY1OLODKfnXt6C
 Vbh7zRwlTMSD27sUOLGoYYKv29nKd+KKYsVZSWb9vFQJYQtk9OEu3e5
X-Developer-Key: i=zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp; a=ed25519;
 pk=aKfDhjcFRLCdA0l1j8nexj59aNDwIexoZawys+SGsOM=
X-Endpoint-Received: by B4 Relay for zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp/20261213 with auth_id=1858
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On distributions that build user space with -fcf-protection (Fedora,
Ubuntu), almost every function starts with ENDBR64, so a uprobe on a
function entry single-steps ENDBR64 out of line on every hit. Commit
e7ed9d9bd037 ("uprobes/x86: Emulate push insns for uprobe on x86")
emulated push because it was the typical first instruction of a
function; with ENDBR64 in front, that emulation no longer applies at
function entries. The uprobe trigger benchmarks do not show the cost,
because their targets are built with __nocf_check since commit
af8d27bf15c8 ("selftests/bpf: Mark uprobe trigger functions with
nocf_check attribute").

Patch 1 emulates ENDBR64 and ENDBR32 like a NOP. This is valid as long
as the kernel does not support indirect branch tracking for user space;
the comment in the patch says what has to change if it ever does.

Patch 2 adds uprobe-endbr and uretprobe-endbr to the trigger benchmarks.
Patch 1 does not depend on it and can be applied on its own.

In a KVM guest on an i5-1240P host, uprobe-endbr goes from 0.38 to
3.15 M/s and uretprobe-endbr from 0.34 to 2.03 M/s, the same as the
-nop targets; patch 1 has the table and a bare-metal comparison.

Other testing, in the same guest:
- The uprobe-related BPF selftests (attach_probe, uprobe,
  uprobe_autoattach, uprobe_multi_test, uprobe_syscall, uretprobe_stack,
  usdt) pass on a lockdep kernel; uretprobe_shadow_stack is skipped
  because the guest has no CET.
- A tracefs uprobe on a function starting with ENDBR32 in a 32-bit task,
  and on one starting with ENDBR64 in a 64-bit task: 2.9-4.6 and
  2.7-4.5 us per probed call before, 0.42-0.64 and 0.38-0.40 us after.
  Every hit is counted, and every call, direct or through a function
  pointer, returns the right value.
Not tested: the patched kernel on bare metal.

Of the FUNC symbols in the Ubuntu 24.04 and Fedora 42 base images, 100%
and 98.6% start with ENDBR64.

An AI assistant (Claude Opus 5.5) drafted the patches and changelogs and
ran the tests; I reviewed and revised everything.

Based on tip/perf/core (9ab83cacdf).

---
Zhengyi Zhang (2):
      uprobes/x86: Emulate ENDBR as NOP
      selftests/bpf: Add uprobe trigger benchmarks on ENDBR64

 arch/x86/kernel/uprobes.c                          | 30 +++++++++++++++++++++-
 tools/testing/selftests/bpf/bench.c                |  4 +++
 tools/testing/selftests/bpf/benchs/bench_trigger.c | 30 ++++++++++++++++++++++
 .../selftests/bpf/benchs/run_bench_uprobes.sh      |  3 ++-
 4 files changed, 65 insertions(+), 2 deletions(-)
---
base-commit: 9ab83cacdf4ce4e00c2240dd2e748166f6132b89
change-id: 20261213-uprobe-endbr-6232f24e0596

Best regards,
-- 
Zhengyi Zhang <zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp>

