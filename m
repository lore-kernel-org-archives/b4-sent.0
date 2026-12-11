From: Weidong Wang <weidongw@illinois.edu>
Date: Thu, 10 Dec 2026 19:17:53 -0600
Subject: [PATCH] nvmet: read the subsystem pointer before dropping
 nvmet_config_sem
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-kbug-l2563-v1-1-74034b0a3e56@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAEBPG2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MD3eyk0nTdHCNTM2NdY+NUIzNj09SkZKNUJaCGgqLUtMwKsGHRsRB
 +cWlSVmpyCcgEpdpaAI7QizZuAAAA
X-Change-ID: 20261210-kbug-l2563-33e2635ebc2e
To: Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>, 
 Chaitanya Kulkarni <kch@nvidia.com>
Cc: Jens Axboe <axboe@kernel.dk>, linux-nvme@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796951873; l=1783;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=RCUcusswd6BMtty7zqRJHSvpOuE7JnGXwPTXcyfPq3Q=;
 b=wVtq5w5krlMB53Y32cju1ch6iVXoQk5wRjxJTWLO/i8miYofu9yBmKg85sj5tDCF+3Wx9r2mA
 x2QcPEWIhS1DeP3bO67RzvGmfYpDUAt9jP0DczpJYDJ0flVjbH47k7C
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nvmet_find_get_subsys() takes a reference on the subsystem, drops
nvmet_config_sem and then returns p->subsys, which reads the
nvmet_subsys_link again. nvmet_port_subsys_drop_link() can free that
link as soon as the semaphore is released, so a host connect racing
with removal of the port's subsystem link reads freed memory. Save the
pointer while the semaphore is held.

Found by a static analysis tool.

Fixes: a07b4970f464 ("nvmet: add a generic NVMe target")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/nvme/target/core.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/nvme/target/core.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/drivers/nvme/target/core.c b/drivers/nvme/target/core.c
index cc1955bc8c84..068c5b8bc919 100644
--- a/drivers/nvme/target/core.c
+++ b/drivers/nvme/target/core.c
@@ -1866,10 +1866,12 @@ static struct nvmet_subsys *nvmet_find_get_subsys(struct nvmet_port *port,
 	list_for_each_entry(p, &port->subsystems, entry) {
 		if (!strncmp(p->subsys->subsysnqn, subsysnqn,
 				NVMF_NQN_SIZE)) {
-			if (!kref_get_unless_zero(&p->subsys->ref))
+			struct nvmet_subsys *subsys = p->subsys;
+
+			if (!kref_get_unless_zero(&subsys->ref))
 				break;
 			up_read(&nvmet_config_sem);
-			return p->subsys;
+			return subsys;
 		}
 	}
 	up_read(&nvmet_config_sem);

---
base-commit: 8a2245e89bc0a3178e90e7aee8b7b2816bf042b1
change-id: 20261210-kbug-l2563-33e2635ebc2e

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

