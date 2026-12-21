From: =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
Subject: [PATCH bpf-next 0/2] libbpf: Fix weak typed ksyms found only in
 kallsyms
Date: Mon, 21 Dec 2026 10:29:00 -0300
Message-Id: <20261221-libbpf-typed-ksyms-kallsyms-v1-0-4bbeb7f63aa4@condado.dev>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/zWMQQqDMBQFrxLe2k81Uiu5Suki0W8NxlTyQ1HEu
 xeF7gaGmR3CybPAqB2Jv178J8KoqlDoRhvfTL6HUdClbiqtKwreuWWgvC3c0yTbLDTZEC5o2gf
 fdV3WbdmjUFgSD3697k+cVeQ141UoOCtMLtnYjef9726zlcwJx/ED49o/AZkAAAA=
X-Change-ID: 20261221-libbpf-typed-ksyms-kallsyms-687e5230380d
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
 linux-kernel@vger.kernel.org, tweek@google.com, Hao Luo <haoluo@google.com>, 
 =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859740; l=2114;
 i=gg@condado.dev; s=20261205; h=from:subject:message-id;
 bh=tMfPZ+K7g7Q4ZnPJ5f5b3JQ94pv74yeXcYtxqy0k9y0=;
 b=kLKJSQxyT8xvHnBue3yE+fgBLNcjc9cPdimI1iiA21lBD+L3KCSIvrcQOm/Lx4s1lZZDJdna2
 /RsQU92YP4TCWnNP7sGC/J8hAH9hrduDaCw9OsCKOttYpAtgegrPv8E
X-Developer-Key: i=gg@condado.dev; a=ed25519;
 pk=iqdtnNU73f31AFToNb/1HhaWgNZlFWKaIzcm7iTVwI4=
X-Endpoint-Received: by B4 Relay for gg@condado.dev/20261205 with auth_id=1757
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An object with a typeless ksym and a weak typed ksym of a global
variable fails to load on a kernel with BTF:

  pseudo btf_id 0 in ldimm64 isn't KIND_VAR or KIND_FUNC

Kernel BTF has only per-CPU variables, so the typed ksym stays
unresolved. But libbpf reads /proc/kallsyms for the typeless one,
kallsyms_cb() sets the typed one from it too, and it is relocated with
BTF id 0. Patch 1 has kallsyms_cb() skip typed ksyms. Patch 2 adds such
a ksym to test_ksyms_weak.

Patch 1 was the first patch of "libbpf: Load objects with weak typed
ksyms on kernels without BTF" [1]. That series is dropped, but this bug
needs no kernel without BTF, so I'm sending it on its own.

How this series was made: I wrote it with Claude Code, an LLM coding
agent. From my instructions it wrote the patches and this letter, and
built and ran the tests below. I reviewed the code, the tests and the
results, and I answer for all of it.

Tested on x86_64 in QEMU with the BPF CI root filesystem, on bpf-next
6eb627effe3d built with the selftests config. ksyms_btf/weak_ksyms
fails with libbpf of bpf-next, with the error above, and passes with
the series. The full test_progs differs only there: 897/9325 passed,
169 skipped, 4/8 failed with the series, 896/9324, 169 and 5/9
without. The other failing tests (attach_probe, file_reader,
uprobe_autoattach, verifier_passes) fail without the series too.

[1] https://lore.kernel.org/bpf/20261209-libbpf-weak-typed-ksyms-no-vmlinux-btf-v3-0-a2edc9dd0560@condado.dev/

---
Geyslan Gregório (2):
      libbpf: Do not resolve typed ksyms through kallsyms
      selftests/bpf: Test a weak typed ksym that only kallsyms has

 tools/lib/bpf/libbpf.c                              |  8 +++++---
 tools/testing/selftests/bpf/prog_tests/ksyms_btf.c  |  2 ++
 tools/testing/selftests/bpf/progs/test_ksyms_weak.c | 10 ++++++++++
 3 files changed, 17 insertions(+), 3 deletions(-)
---
base-commit: 6eb627effe3d01088c29ad34b9d9434141efd8a3
change-id: 20261221-libbpf-typed-ksyms-kallsyms-687e5230380d

Best regards,
-- 
Geyslan Gregório <gg@condado.dev>

