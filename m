From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/3] bus: mhi: host: Harden channel, event ring, and
 doorbell bounds checks
Date: Sat, 26 Dec 2026 11:47:30 +0000
Message-Id: <20261226-bus-mhi-host-bounds-v1-0-d08d61eb9237@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NWw6DIBQFt2Lud0kQEYxbafzgcak0UVsuNE2Me
 y+t/ZxkzpwdCFNEgrHZIeErUtzWCu2lATeb9YYs+soguFCtEIrZQmyZI5s3ysxuZfXE+CCkM6H
 vlLZQl4+EIb5/1et0MhV7R5e/qb+R8FnqXT41sIaQuW1ZYh4b7oR1GrUOg5H1t/fKm04bLodKA
 bX30qKQMB3HB4R0/I/DAAAA
X-Change-ID: 20261226-bus-mhi-host-bounds-0824caf5367b
To: mani@kernel.org
Cc: linux-kernel@vger.kernel.org, jeff.hugo@oss.qualcomm.com, 
 linux-arm-msm@vger.kernel.org, mhi@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285650; l=1574;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=dw8XDFEmPpJY1FvowN7uKBJqP6kLTYIgkOWbcraVKtw=;
 b=K3hrj3HExbrwGVXl5wn9y/9sfmpvSS3Xv322nEG5NQvQs/NFfUqoW6iP+ue8rQskcpiuIV0a2
 j7lL4lRJJOYC9/6kaL0QhQiem5IxqCxCKL0QT4jNtq8qq7GcOQEO72v
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 3-patch series hardens MHI host configuration and doorbell offset
validation against invalid controller configurations and malformed MMIO
offsets:

1. Reject zero or negative event ring counts in parse_ev_cfg() and
   validate ch_cfg->event_ring < config->num_events in parse_ch_cfg().
2. Fix CHDBOFF and ERDBOFF bounds checks in mhi_init_mmio() (prevent
   unsigned underflow, include the wake doorbell slot and max_chan
   beyond 127, allow exact-fit offsets, prevent 32-bit multiplication
   overflow, and avoid u32 val += 8 wraparound in both doorbell loops).
3. Validate CHDBOFF in mhi_pci_generic_edl_trigger() before writing the
   EDL doorbell register.

All four in-tree MHI controller configurations (pci_generic, ath11k,
ath12k/wifi7, and qaic) satisfy the tightened checks.

Testing:
- Compile-tested only on v7.4-rc7 (arm64 W=1 KCFLAGS=-Werror). Not
  runtime-tested against malformed configurations or doorbell offsets.

---
Jiang Tianyou (3):
      bus: mhi: host: Validate channel event ring indices and count
      bus: mhi: host: Fix doorbell offset bounds checks in mhi_init_mmio()
      bus: mhi: pci_generic: Validate CHDBOFF before writing EDL doorbell

 drivers/bus/mhi/host/init.c        | 40 ++++++++++++++++++++++++++++----------
 drivers/bus/mhi/host/pci_generic.c | 10 ++++++++++
 2 files changed, 40 insertions(+), 10 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261226-bus-mhi-host-bounds-0824caf5367b

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

