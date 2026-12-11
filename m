From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 22:18:15 +0000
Message-Id: <20261211-jammy-2026-72200-v1-0-10798c0c9691@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAKh2HGsC/yWMQQ7CIBBFr9LM2kkAtVqvYlwMdLA0FhqmGk3Tu
 wu6fC//vxWEc2CBS7NC5leQkGIBvWvADRTvjKEvDEaZVhutcaRp+mBFPBmjFHo6un3XnT0dWii
 3ObMP71/yevuzPO3IbqmdurAkjDZTdENVwrFfUnpg9bBtX/Bj7u6UAAAA
X-Change-ID: 20261211-jammy-2026-72200-fa5c3998fa46
Subject: [SRU][Jammy][PATCH 0/1] CVE-2026-72200
To: kernel-team@lists.ubuntu.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797027496; l=911;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=/aWfkMZtR1sbrF8OUFbXZd5WzmTIlqTAqOBx8/+gblk=;
 b=Prmxk7sNMoF/lOpcNkQnrcXd4c/QziGCtszr0h1am20W98yOZvk+ETP+3pqpDP0KQvTKoZtbA
 3YVrlI5XGJDATj+iPU8qkbpwwA/o9Ex0bUctOouGDL0fQlqp9WBFKbq
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

[Impact]
The legacy NTFS runlist decoder can overflow its signed logical cluster
number accumulator when reading malformed mapping pairs.

[Fix]
Pick the upstream checked addition. Overflow uses the existing corruption
error and temporary runlist cleanup.

[Test Plan]
Both kernels built fs/ntfs/runlist.o with W=1 and matching diagnostics,
built bzImage and booted under KVM. The initial builds configured
legacy NTFS as a module. The independent boots enabled it as built-in.
The malformed mapping-pairs case was outside runtime coverage.

[Where problems could occur]
Watch handling of valid sparse and fragmented legacy NTFS runlists and
mount error reporting.

---
Samuel Moelius (1):
      ntfs: detect mapping-pairs LCN accumulator overflow

 fs/ntfs/runlist.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)
---
base-commit: 29d6deffc4ca6f73143cae15da680259895be0d6
