From: =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
Subject: [PATCH bpf-next v2 0/3] libbpf: Load objects with weak typed ksyms
 on kernels without BTF
Date: Mon, 07 Dec 2026 09:01:15 -0300
Message-Id: <20261207-libbpf-weak-typed-ksyms-no-vmlinux-btf-v2-0-92ae7ea3ed1a@condado.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/5WOSw6CMBRFt9K8MU+hEUFG7sM46OdVGqUlba0Qw
 t4NJC7A8c095ywQKViK0LEFAmUbrXfQMV4wUL1wD0KroWPAS36ueFnjy0o5GvyQeGKaR9L4jPM
 Q0XnMw8u694QyGZTVxbSqFu2Ft1AwGAMZO+2iG2wAR1OCe8FAikgog3Cq30S/7TiImChs397G5
 MO8N+ZqJ/ybkysssWmUOp+4afRJXpV3Wmh/0JThvq7rF+QXunQKAQAA
X-Change-ID: 20261205-libbpf-weak-typed-ksyms-no-vmlinux-btf-b19f8c5a8928
To: bpf@vger.kernel.org
Cc: Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, Samuel Wu <wusamuel@google.com>, 
 Shuah Khan <shuah@kernel.org>, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, tweek@google.com, 
 =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796644882; l=4519;
 i=gg@condado.dev; s=20261205; h=from:subject:message-id;
 bh=7WJLbvr3LMsroDCh7FRzJTU/JY1Z6nuwhQYma6yl/PM=;
 b=MO8F4fFh9+/SrcZNqIKanIUpqj5lW3QlJio3pLUSsBoe6KS/o5L8N5Wbsn48j+mxQu/Nr2LsC
 cd7TrbRKlWQCrTowW0/p/lz4STpCtS3Xn4KrTskP1tVFjHxv9gY88Ek
X-Developer-Key: i=gg@condado.dev; a=ed25519;
 pk=iqdtnNU73f31AFToNb/1HhaWgNZlFWKaIzcm7iTVwI4=
X-Endpoint-Received: by B4 Relay for gg@condado.dev/20261205 with auth_id=1757
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A program can declare a kfunc __weak, test it with bpf_ksym_exists() and
call it only where it exists. On a kernel built without
CONFIG_DEBUG_INFO_BTF this fails: any typed ksym makes libbpf load
vmlinux BTF, and the object load fails with -ESRCH even when every
typed ksym is weak. We hit this with bpf_preempt_disable() and
bpf_preempt_enable(), declared weak in a tracing program that also runs
on Ubuntu 20.04 kernels older than 5.4.0-92, which have no BTF.

Patch 1 stops kallsyms_cb() from resolving typed ksyms. Without it, a
weak typed variable that kernel BTF lacks is relocated with BTF id 0
when the object also has a typeless ksym, and the verifier rejects the
program. Patch 2 would run into that on every kernel without BTF.

Patch 2 has bpf_object__resolve_ksyms_btf_id() load vmlinux BTF itself
and leave the typed ksyms unresolved when there is none.
bpf_object__resolve_externs() still rejects an unresolved strong one.

Patch 3 adds a ksyms_btf subtest. The test kernel has BTF, so a child
hides /sys/kernel/btf in its own mount namespace.

How this series was made: I wrote it with Claude Code, an LLM coding
agent. From my instructions it traced the failure, wrote the patches
and this letter, searched the bpf archive for earlier discussion, and
built and ran the tests below. I reviewed the code, the tests and the
results, and I answer for all of it.

Tested on x86_64 with the selftests config, in QEMU with the BPF CI
root filesystem, with libbpf of bpf-next ("base") and with the series:

1. A kernel built without CONFIG_DEBUG_INFO_BTF and a small loader:

   object                               base     series
   the object of patch 3                -ESRCH   loads, ksyms absent
   weak typed ksyms and CO-RE,          -ESRCH   loads, ksyms absent,
     btf_custom_path from pahole                 CO-RE read correct
   the same, no btf_custom_path         -ESRCH   -ESRCH
   weak and strong typed ksyms          -ESRCH   -ESRCH
   strong typed ksyms (test_ksyms_btf)  -ESRCH   -ESRCH
   weak kfunc called without a guard    -ESRCH   verifier rejects it
   the example of patch 1               -ESRCH   loads

   "Error loading vmlinux BTF: -ESRCH" is printed in every case. For
   the unguarded call the log reads "kfunc 'bpf_rcu_read_lock' is
   referenced but wasn't resolved".

2. The same kernel built with BTF. Every object loads with both and
   its ksyms resolve, except the example of patch 1, which base
   rejects ("pseudo btf_id 0 in ldimm64 isn't KIND_VAR or
   KIND_FUNC"). With /sys/kernel/btf hidden, the object of patch 3
   behaves as on the kernel without BTF. With a garbage or an empty
   /sys/kernel/btf/vmlinux, it fails to load.

3. "./test_progs -d @DENYLIST" on the kernel with BTF, linked
   statically, with the series and with the same tests on base:

     series:  Summary: 894/9278 PASSED, 169 SKIPPED, 4/8 FAILED
     base:    Summary: 893/9276 PASSED, 170 SKIPPED, 5/9 FAILED

The new subtest fails with base and passes with the series.
   build_id/raw-tp-nofault-paged-out was skipped in the base run and
   passed in the other. attach_probe/uprobe-lib, file_reader,
   uprobe_autoattach and three verifier_passes fixups subtests fail in
   both runs.

---
Changes in v2:
- Patch 2: load vmlinux BTF in bpf_object__resolve_ksyms_btf_id() and
  treat -ESRCH there as no BTF, instead of the enum in
  obj_needs_vmlinux_btf(). The "Error loading vmlinux BTF" warning
  stays. (Alexei)
- Patch 3: one object without CO-RE and one subtest. (Alexei)
  A missing /sys/kernel/btf no longer fails the subtest. (sashiko)
- Kernel style for multi-line comments. (Alexei, sashiko)
- Link to v1: https://lore.kernel.org/r/20261205-libbpf-weak-typed-ksyms-no-vmlinux-btf-v1-0-77cc642f7d4b@condado.dev

---
Geyslan Gregório (3):
      libbpf: Do not resolve typed ksyms through kallsyms
      libbpf: Load objects with weak typed ksyms on kernels without BTF
      selftests/bpf: Test weak typed ksyms without vmlinux BTF

 tools/lib/bpf/libbpf.c                             | 26 ++++-----
 tools/testing/selftests/bpf/prog_tests/ksyms_btf.c | 65 ++++++++++++++++++++++
 .../selftests/bpf/progs/test_ksyms_weak_no_btf.c   | 33 +++++++++++
 3 files changed, 111 insertions(+), 13 deletions(-)
---
base-commit: 653033585181fecef93476a030e8b6a4abad65cc
change-id: 20261205-libbpf-weak-typed-ksyms-no-vmlinux-btf-b19f8c5a8928

Best regards,
-- 
Geyslan Gregório <gg@condado.dev>

