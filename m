From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.18.y 0/2] Two BPF fixes for 6.18.y
Date: Sat, 12 Dec 2026 02:19:46 +0000
Message-Id: <20261212-bpfjit-618-v1-0-7e65b6197763@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEKvHGsC/0WNzQ7CIBCEX6XZs1SXNIi+ivHAz9ZuY6ABNJqm7
 y7oweN8mflmhUyJKcO5WyHRkzPHUAPuOnCTCTcS7GsGeZAKJUphl3HmIhRq4QjNiYajpsFDHSy
 JRn59ZRdQPer+Ddcfzw87kyvN1JrWZBI2meCmhjIFX2K8i8b3/wfYtg/lO5XBoQAAAA==
X-Change-ID: 20261212-bpfjit-618-ce1a9e478e4d
To: stable@vger.kernel.org
Cc: Alexei Starovoitov <ast@kernel.org>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Daniel Borkmann <daniel@iogearbox.net>, Andrii Nakryiko <andrii@kernel.org>, 
 bpf@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797041986; l=1374;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=64ORYK0R5MKCTpeUAYm+ZZmlRhhcAzmSGRR+Oo8AyoY=;
 b=wUivq+yLGehVXt0yYlcLy1owqWlBF3JaMoPL18Mll0RZ/I5THhJM8L1kjXKVxzB1FIA0EN/7k
 zgZBuxYYAHODwZpNDLtrfAuXQvncDAlJ6TtEvYLjS6dVcleZ/AgKxQa
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These fix CVE-2026-98816 and CVE-2026-98813. The first rejects a blinded
jump whose offset no longer fits in s16 instead of truncating it. The
second takes a reference on the map BTF for the hash map's allocator
destructor context, since that context can outlive the map.

Tested on v6.18.67: allmodconfig W=1 builds of kernel/bpf/core.o and
kernel/bpf/hashtab.o, base vs patched, no new warnings. Both kernels
boot under QEMU/KVM with KASAN. A 32,772-instruction program with a long
backward jump triggers a KASAN use-after-free in the x86 JIT on base;
the patched kernel rejects it (ENOTSUPP). Hash maps with graph and timer
BTF fields are created and freed without KASAN reports on the patched
kernel.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Alexei Starovoitov (1):
      bpf: Fix overflow of jump offset in constant blinding

Kumar Kartikeya Dwivedi (1):
      bpf: Hold map BTF for the memory allocator destructor record

 kernel/bpf/core.c    | 11 +++++++++--
 kernel/bpf/hashtab.c | 17 ++++++++++++++++-
 2 files changed, 25 insertions(+), 3 deletions(-)
---
base-commit: 18432203ad73e7a43af5a25973d8c8f0746a8121
change-id: 20261212-bpfjit-618-ce1a9e478e4d

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

