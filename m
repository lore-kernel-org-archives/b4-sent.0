From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 23:18:40 +0000
Message-Id: <20261211-jammy-2026-64025-v1-0-21664b6d6663@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANCEHGsC/yWMyw6CMBBFf4XM2knoUEn0V4yLPgYpkdZ00GgI/
 06Ly3Ny71lBOAcWuDYrZP4ECSkWUKcG3GjigzH4wkAt9YqUwsnM8w8rYq9bOqMhq/ygO7p0Gsr
 tlXkI3yN5u/9Z3nZit9ROXVgjjDab6MaqhKNfUnpi9bBtO5VU7V2UAAAA
X-Change-ID: 20261211-jammy-2026-64025-a2b1df432934
Subject: [SRU][Jammy][PATCH 0/1] CVE-2026-64025
To: kernel-team@lists.ubuntu.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797031120; l=1016;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=ZmdZHtbw8gQJgGall2J2jvx28PwIoc+PK33YKRhyTGg=;
 b=yKk0rpYupgiHkS0r6z/jOIW1PgpKMR5s3pO/4L+3rzopeiZTdn+oaSnO6Fo08v1fXsCqgD3VX
 V+QDMKGhDYoA1RcucNSnb6W0r7vojqF9QkxSTY5uXWOffiSaGVqk7WA
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

[Impact]
The sockmap verdict callback can interfere with software TLS receive
handling on a shared socket.

[Fix]
Use the upstream TLS receive guard in Jammy's read_sock callback.
Preserve the existing socket reader fallback.

[Test Plan]
Both kernels built net/core/skmsg.o with W=1 under Jammy generic and
allmodconfig and booted under KVM. Both passed 179 TLS selftests in a
separate TLS configuration. The sockmap runs also matched. All four
sockmap_ktls disconnect cases returned EOPNOTSUPP, and test_sockmap
passed 40 of 42 cases with the same two kTLS SOCKHASH failures. The
receive race was outside runtime coverage.

[Where problems could occur]
Watch TCP data-ready and receive behavior when attaching or detaching TLS
and BPF socket programs.

---
Xingwang Xiang (1):
      bpf, skmsg: fix verdict sk_data_ready racing with ktls rx

 net/core/skmsg.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)
---
base-commit: 29d6deffc4ca6f73143cae15da680259895be0d6
