From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.12.y 0/2] Two blk-mq fixes for 6.12.y
Date: Sat, 12 Dec 2026 03:33:20 +0000
Message-Id: <20261212-blkmq-612-v1-0-331bc7ad0c1b@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIDAHGsC/z2NSwrCQBBErxJ6bcd0g4F4FXExn44ZjROdjqKE3
 N0ZBXdVj0fVAiopiMK+WiDJM2iYYi60qcANJp4Eg88duOGWmBjteLneMWc0TjrfM+2o6SD7tyR
 9eH23DtDWxPUbjj+uD3sWN5ehYlqjgjaZ6IaCVKKfp2nEwrf/A1jXD0uh0eyfAAAA
X-Change-ID: 20261212-blkmq-612-ace9df215109
To: stable@vger.kernel.org
Cc: Ming Lei <ming.lei@redhat.com>, Jens Axboe <axboe@kernel.dk>, 
 Josef Bacik <josef@toxicpanda.com>, linux-block@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046400; l=1218;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=TDutJ5aVDqvht/gXYLevZIMwOvDWsF2pVPVAvuT0CuM=;
 b=RkkmHSgDGQBplrwdjUrD/8MIUB2/L2raGmMX4sfYaGfsMLioWn4RDZl0LJZMkGjvuhsoRfl44
 ivIzzdddSv5CrXeuBmnaq5B2Z0PSA635krA8yBTXujF+pl18NBS+vDk
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These backport the fix for CVE-2026-139120 with its upstream ordering
prerequisite. Queue setup in blk_mq_init_allocated_queue() reads
set->nr_hw_queues, the tags and the maps while a concurrent
blk_mq_update_nr_hw_queues() can change them; patch 2 takes
tag_list_lock across the setup, and patch 1 moves the tag set
registration so that works.

Tested on v6.12.121: allmodconfig W=1 build of block/blk-mq.o, base vs
patched, no new warnings. The patched kernel boots under QEMU/KVM and
sets up queues on null_blk devices (nullb0, nullb1). The race itself was
not reproduced; the locking was checked against the source.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Josef Bacik (1):
      blk-mq: set up a queue under tag_list_lock

Ming Lei (1):
      block: move blk_mq_add_queue_tag_set() after blk_mq_map_swqueue()

 block/blk-mq.c | 23 +++++++++++++++++++----
 1 file changed, 19 insertions(+), 4 deletions(-)
---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261212-blkmq-612-ace9df215109

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

