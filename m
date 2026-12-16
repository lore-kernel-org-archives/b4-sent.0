From: John Earle <John.Earle@Blackchamber.io>
Subject: [PATCH bpf 0/3] libbpf: Fix btf__relocate() on non-split BTF and
 split base BTF
Date: Tue, 15 Dec 2026 19:34:17 -0500
Message-Id: <20261215-btf-relocate-split-base-v1-0-5d742a416c02@Blackchamber.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIncIWsC/yWMQQ6CMBBFr0JmbaM0IsWrEBdtncoYLM1MNSaEu
 9vi8r+891cQZEKBa7MC44eEllhGe2jATzY+UNG9bNAnfWl12ymXg2KcF28zKkkzZeWsoDIm6L4
 fTHceHJQ6MQb67s8juBTg9ofydk/0uX5WbW8d2+iniop4fFnJyLBtP4ku0MydAAAA
X-Change-ID: 20261215-btf-relocate-split-base-88f27798549b
To: Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, Shuah Khan <shuah@kernel.org>
Cc: Alan Maguire <alan.maguire@oracle.com>, bpf@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, John Earle <John.Earle@Blackchamber.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797381266; l=2013;
 i=John.Earle@Blackchamber.io; s=20261216; h=from:subject:message-id;
 bh=cIj1Qyjg24lWoJn8EFFduDQeoeFbeEBcnzFHp/FNqwY=;
 b=6ZDl/VmJ97TBccQEwoX0VHlWHVtdr1Zn+ub7ZYhDVKaM/1fN8aO9ip9XlQ7blNDY5rCj+yAHt
 A9uaGVCg713BePhXQZzLyJWiB8oLmiY0AFNcTM/5AkjdXLaBmLrI5ih
X-Developer-Key: i=John.Earle@Blackchamber.io; a=ed25519;
 pk=8/3O4pRk65ivk41y2BSa1u9/x8MvMcsIZaktS2alN9c=
X-Endpoint-Received: by B4 Relay for John.Earle@Blackchamber.io/20261216 with auth_id=1894
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btf__relocate() trusts two assumptions it never checks:

- btf is split BTF. On non-split BTF, the distilled base is NULL and
  btf__type_cnt(NULL) dereferences it (patch 1).
- base_btf is not split. On split base BTF, base_name_cnt[] is indexed
  past its end with base name offsets, and split string offsets are
  rewritten without the base's start_str_off (patch 2).

The second one is reachable from bpftool's documented multi-split option
with genuine kernel BTF. On a 5.15 kernel, br_netfilter's BTF was
distilled with btf__distill_base() and wrapped in an object with .BTF and
.BTF.base sections. Then this command crashes in 5 of 5 runs:

  bpftool -B /sys/kernel/btf/vmlinux -B /sys/kernel/btf/bridge \
          btf dump file br_netfilter_distilled.o

It also crashes with btrfs, drm, ib_core or dummy as the second base.
With the counter array made large enough to avoid the crash, the relocated
types get wrong names. So relocation against split base BTF never worked,
and both patches return -EINVAL.

The kernel's own use (module BTF against vmlinux BTF) hits neither case.

Patch 3 adds a btf_distill subtest for each case. Each fails under ASAN
without its fix (SEGV at btf_relocate.c:458; heap-buffer-overflow at
btf_relocate.c:234), and with the series all 11 btf_distill subtests
pass.

Tested on libbpf v1.9 (cd87fc1534600d92aaaad4b8bc086d0b3b2da4f5) with
bpftool v7.9.0.

---
John Earle (3):
      libbpf: Reject non-split BTF in btf__relocate()
      libbpf: Reject split base BTF in btf__relocate()
      selftests/bpf: Test btf__relocate() with non-split BTF and split base

 tools/lib/bpf/btf_relocate.c                       | 11 +++-
 .../testing/selftests/bpf/prog_tests/btf_distill.c | 74 ++++++++++++++++++++++
 2 files changed, 84 insertions(+), 1 deletion(-)
---
base-commit: cbea40d5e08a7bd64f5527af71782f965f4f40b2
change-id: 20261215-btf-relocate-split-base-88f27798549b

Best regards,
--  
John Earle <John.Earle@Blackchamber.io>

