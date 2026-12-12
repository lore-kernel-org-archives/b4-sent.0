From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.18.y 0/2] BPF memory allocator fix for 6.18.y
Date: Sat, 12 Dec 2026 05:56:16 +0000
Message-Id: <20261212-bpfmac-618-v1-0-d9ed5ce01370@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAADiHGsC/0WNwQ6CMBBEf4Xs2aJdSVP8FeKhXRap0UK6aDSEf
 7fVg8d5mXmzgnAKLHCqVkj8DBKmmIPeVUCjixdWoc8Z8IBGo0bl5+HuSBltFRK22FpqjtRAHsy
 Jh/D6yjowtbb1G84/Lg9/ZVqKqTS9E1Y+uUhjQcKxX6bppgrf/x9g2z7w7uRNoQAAAA==
X-Change-ID: 20261212-bpfmac-618-2c29298c43c4
To: stable@vger.kernel.org
Cc: Alexei Starovoitov <ast@kernel.org>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Daniel Borkmann <daniel@iogearbox.net>, Andrii Nakryiko <andrii@kernel.org>, 
 bpf@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797054977; l=1131;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=3cS4+rKJTAh/TKPojZFb7mkb8adSRrVpGrfaFsX9aM8=;
 b=qHIYwGnTKkIqeEatjTauZu1Qe0IipL3h3z8ckv21BxM/uL7owmoIqjg9AKVkVV6EBBo3sWc/P
 Y8M19xY3ew3DCCxj5QCqmMQ9Q9WBXlCDfCb3mwGsE/zQI3tXyAkR3+Y
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This backports the fix for CVE-2026-98789 with the upstream helper
split it builds on. Without it, __free_rcu() can return the Tasks Trace
callback state to idle while free_by_rcu_ttrace has been refilled, and
those objects are never freed if the cache does no further bulk work.

Tested on v6.18.67: allmodconfig W=1 builds of kernel/bpf/memalloc.o,
base vs patched, no new warnings. Under QEMU/KVM, the upstream
bpf_ma_ttrace callback-progress test leaves an object pending on the
base kernel and passes with both patches applied.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Alexei Starovoitov (2):
      bpf: Factor out __do_call_rcu_ttrace()
      bpf: Fix objects stuck in free_by_rcu_ttrace

 kernel/bpf/memalloc.c | 57 ++++++++++++++++++++++++++++++++++++++++++---------
 1 file changed, 47 insertions(+), 10 deletions(-)
---
base-commit: 18432203ad73e7a43af5a25973d8c8f0746a8121
change-id: 20261212-bpfmac-618-2c29298c43c4

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

