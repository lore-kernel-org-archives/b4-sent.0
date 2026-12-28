From: Jing Lin <kayano050408@gmail.com>
Subject: [PATCH v13 0/5] usb: gadget: gadgetfs: fix ep0 request lifetime
 and control races
Date: Mon, 28 Dec 2026 20:32:53 +0900
Message-Id: <20261228-gadgetfs-ep0-v13-0-f8b718b57bc1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAOVIMmsC/33NQQ6CMBAF0KuYrq3pDLRSV97DuCjtgDUKhiLRG
 O5uiwuJRpd/8t+fBwvUeQpss3iwjgYffNvEANlywezBNDVx7+KBoUAFgIrXxtXUV4HTRfDKIkq
 ZCWnWkkVy6ajyt2lvt3/lcC2PZPu0kRoHH/q2u08PB516P6YHzQUvoMxVbhWpHLb12fjTyrZnl
 qYHEP80iMSNc8ppayzhF4c3R8BPDpGbrASdq0I4J784zjjKT46Ra5BakFzrrHBzPo7jEwZTwiV
 4AQAA
X-Change-ID: 20261126-gadgetfs-ep0-fc2255305a75
To: Neill Kapron <nkapron@google.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Alan Stern <stern@rowland.harvard.edu>, linux-usb@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 syzbot+c73e1942197af9f54ca3@syzkaller.appspotmail.com, 
 stable@vger.kernel.org, Jing Lin <kayano050408@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798457604; l=9233;
 i=kayano050408@gmail.com; s=20261106-gadgetfs-gmail;
 h=from:subject:message-id; bh=1orBB+17Wz08zNgo6EUKNt509SPwvw5iJ0gyOeK3NFM=;
 b=GaqKBZnJ2eEFEQeZbTOGZLytWK4TDKs3vL0hHPquYzTl9NDuI4wSBzk4HyOHFU+1gRd/EU2sN
 dl2AzhaL6THB5rRc22TmSBJD45VBdQ7zKlhvZhJ6oqMs7Du20prsLOU
X-Developer-Key: i=kayano050408@gmail.com; a=ed25519;
 pk=DtAI52kU3F0sVbAiS4n+5b4UKMnVF398eKHlj3H9KBY=
X-Endpoint-Received: by B4 Relay for kayano050408@gmail.com/20261106-gadgetfs-gmail with auth_id=1433
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes the ep0 request lifetime on unbind, setup_abort state
races, lost completed control-OUT transfers and control-IN copy races,
event counter underflow, and the const cast in gadgetfs_setup().

1/5 tracks active ep0 requests with separate dev->req (data stages) and
    dev->status_req (0-length transfers), removes dynamic ep0 request
    buffer allocation and clean_req(), unlocks dev->lock around
    usb_ep_set_halt() (guarding UDCs without ep0 set_halt), protects
    dev->gadget_registered under dev->lock, and dequeues and waits (with
    a 1-second timeout) before freeing ep0 requests in gadgetfs_unbind().
2/5 fixes setup_abort tracking across ep0_poll(), gadgetfs_disconnect(),
    gadgetfs_bind(), ep0_read() waits, and gadgetfs_setup(), while
    preserving active ep0 transfer state across gadgetfs_suspend().
3/5 saves newly arriving SETUP packets in dev->pending_setup while ep0
    is busy, while ep0_read() or ep0_write() is copying to or from
    dev->rbuf, or while a completed control-OUT payload has not yet been
    read, and replays them once ep0 is idle (asynchronously via
    gadgetfs_wq from completion and setup context).
4/5 dequeues ep0 events before dropping dev->lock for copy_to_user() to
    prevent dev->ev_next underflow.
5/5 removes the const cast on ctrl->wLength in gadgetfs_setup().

The setup() callback runs in atomic context and may not sleep, so a
mutex cannot serialize it against ep0_read() and ep0_write(); shared ep0
state remains protected by dev->lock.

---
Changes in v13:
- Preallocate a dedicated immutable 0-length status request
  (dev->status_req) with ep0_status_complete(), ep0_zlp_queued, and
  ep0_zlp_seq separate from dev->req, preventing 0-length transfers or
  late status completions from clobbering active data transfers while
  still working on UDCs (mtu3, bdc, at91_udc) that never complete
  0-length ep0 requests and preserving unbind tracking across
  was_queued/completion races (1/5, 3/5).
- Remove usb_ep_dequeue() from queue_ep0_*() so UDCs that stall and
  reset ep0 on dequeue (dwc3, renesas_usbf, aspeed-vhub) do not abort
  newly arrived SETUPs and UDCs without ep0 dequeue (mtu3, musb) do not
  lose track of queued requests.  In gadgetfs_unbind(), unconditionally
  wait with a 1-second timeout after usb_ep_dequeue() for both dev->req
  and dev->status_req because -EINVAL on SMP mid-giveback and
  -EOPNOTSUPP on bdc do not guarantee completion has finished (1/5, 3/5).
- Check dev->gadget->ep0->ops->set_halt before calling usb_ep_set_halt()
  in halt_ep0() so UDCs without ep0 set_halt (such as aspeed-vhub) do
  not dereference a NULL callback (1/5).
- Return -EBUSY (instead of silently dropping SETUPs) from the ep0-busy
  guard in 1/5 for bisection and standalone backport safety; 3/5 upgrades
  it to save-and-replay (1/5, 3/5).
- Defer replaying a pending SETUP that arrived during queue_ep0_status()
  via ep0_zlp_defer_replay until ep0_status_complete() runs instead of
  replaying while dev->status_req is still queued on ep0, and replay
  pending SETUPs asynchronously on gadgetfs_wq from ep0_complete(),
  ep0_status_complete(), and gadgetfs_setup(), with cancel_work_sync()
  in gadgetfs_unbind(), avoiding UDC re-entrancy and recursive UDC
  spinlock deadlocks (such as cdns2/cdns3 pending_status_wq invoking
  ep0_status_complete() under the UDC lock) (3/5).
- Check STATE_DEV_UNBOUND before setup_abort in ep0_poll() so EPOLLHUP |
  EPOLLERR is not masked after disconnect+unbind in STATE_DEV_SETUP, and
  reset dev->setup_abort in gadgetfs_bind() so stale aborts do not leak
  across unbind+rebind while the ep0 fd stays open (1/5, 2/5).
- Preserve active ep0 transfer state across gadgetfs_suspend() instead of
  clearing it and discarding GADGETFS_SETUP: unlike disconnect or reset,
  USB suspend/LPM does not reset UDC ep0 state machines or dequeue
  requests, and halting/dequeuing in suspend is unsafe on clock-gated
  UDCs such as dwc2 (2/5, 3/5).
- Link to v12: https://patch.msgid.link/20261225-gadgetfs-ep0-v12-0-91590e57938d@gmail.com

Changes in v12:
- Drop v11 2/6 (per-write memdup_user() in ep0_write()); instead guard
  ep0_write()'s copy_from_user() on dev->rbuf with dev->ep0_copying and
  the SETUP deferral/replay path in 3/5, and transition dev->state to
  STATE_DEV_CONNECTED before copying without holding udc_usage across
  user copies (1/5, 3/5).
- Reject len > sizeof(dev->rbuf) in setup_req() and drop clean_req() and
  dev->ep0_req_buf since gadgetfs_setup() already clamps transfers to
  RBUF_SIZE (1/5).
- Avoid leaving dev->ep0_req_queued set for 0-length requests so UDCs
  that never invoke req->complete() for delayed-status requests do not
  wedge ep0; track 0-length submissions in dev->ep0_zlp_queued while
  serializing usb_ep_queue() with dev->ep0_submitting, dequeue a raced
  0-length request before replaying pending_setup, and add a 1-second
  timeout to the unbind wait (1/5, 3/5).
- Protect dev->gadget_registered with dev->lock, release dev->lock
  around usb_ep_set_halt() via halt_ep0(), only wake dev->wait from
  ep0_complete() on STATE_DEV_UNBOUND, call setup_req(..., 0) and drop
  the redundant dev->state != STATE_DEV_SETUP check in gadgetfs_setup(),
  discard queued GADGETFS_SETUP events on unbind, and keep
  dev->state = STATE_DEV_CONNECTED before queue_ep0_req() in ep0_read()'s
  0-length ACK path so disconnect/unbind cannot be clobbered and a fast
  follow-up SETUP does not falsely trigger setup_abort (1/5).
- Report EPOLLIN | EPOLLOUT (without clearing setup_abort) in ep0_poll()
  and EPOLLHUP | EPOLLERR in STATE_DEV_UNBOUND (returning -ESRCH from
  O_NONBLOCK ep0_read() once events are drained), remove the redundant
  local state variable in ep0_read(), use wait_event_interruptible_lock_irq(),
  clarify the ep0_check_abort() comment, and discard GADGETFS_SETUP and
  record setup_abort on GADGETFS_SUSPEND (1/5, 2/5).
- Simplify pending-setup replay in 3/5 (remove setup_generation and the
  extra generation checks), allow STATE_DEV_SETUP in replay, serialize
  replay and setup with dev->ep0_setup_active, clear dev->setup_pending
  on disconnect even from STATE_DEV_UNCONNECTED and on suspend/unbind,
  and abort ep0_write() if suspend/disconnect/unbind happens during
  copy_from_user() (3/5).
- Link to v11: https://patch.msgid.link/20261212-gadgetfs-ep0-v11-0-a3b194680dd5@gmail.com

Changes in v11:
- Declare ep0_req_queued and the new ep0 state flags as 1-bit bitfields
  in struct dev_data, and drop unrelated whitespace changes across the
  series (1/6, 4/6, 5/6).
- Drop the unused ep parameter from clean_req(), unify ep0 completion
  handling in ep0_complete() via setup_out_pending instead of adding
  dev_req_complete(), and simplify the buffer allocation check in
  setup_req() (1/6, 2/6, 4/6).
- Avoid returning -EBUSY from gadgetfs_setup() when dev->ep0_req_queued
  is set so ep0 is NAKed rather than halted, and defer and replay setups
  arriving while dev->ep0_req_queued is active alongside unread
  control-OUT payloads (1/6, 4/6).
- Clear setup_abort unconditionally on generation mismatch in
  ep0_write(), drop the redundant !dev->setup_in check, and prepare
  dev->req through setup_req() instead of open-coding the busy checks
  and request fields (2/6, 4/6).
- Link to v10: https://patch.msgid.link/20261126-gadgetfs-ep0-v10-0-8add6d9cace2@gmail.com

Changes in v10:
- Re-check setup_abort and dev->state in ep0_read() after waking from
  the event wait before jumping to scan: (3/6).
- Track the active control-OUT request with dev->setup_out_generation so
  ep0_complete() ignores requests superseded before completion, and
  check setup_generation in the ep0_read() control-OUT wait path (4/6).
- Recheck dev->state and dev->setup_generation after queue_ep0_req()
  re-acquires dev->lock in gadgetfs_do_setup(), increment
  setup_generation on disconnect and unbind, and verify generation and
  state before calling usb_ep_set_halt() in ep0_process_pending_setup()
  (4/6).
- Link to v9: https://patch.msgid.link/20261126-gadgetfs-ep0-v9-0-81b464c6e641@gmail.com

To: Neill Kapron <nkapron@google.com>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: Alan Stern <stern@rowland.harvard.edu>
Cc: linux-usb@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: syzbot+c73e1942197af9f54ca3@syzkaller.appspotmail.com
Cc: stable@vger.kernel.org
Signed-off-by: Jing Lin <kayano050408@gmail.com>

---
Jing Lin (5):
      usb: gadget: gadgetfs: fix ep0 request lifetime on unbind
      usb: gadget: gadgetfs: fix ep0 setup_abort tracking and reporting
      usb: gadget: gadgetfs: NAK new setups while ep0 buffer is in use
      usb: gadget: gadgetfs: prevent ep0 event counter underflow
      usb: gadget: gadgetfs: avoid writing through the const setup pointer

 drivers/usb/gadget/legacy/inode.c | 788 +++++++++++++++++++++++++++++---------
 1 file changed, 605 insertions(+), 183 deletions(-)
---
base-commit: 90d6263e867be7089b3d3323bef8d2accd327c77
change-id: 20261126-gadgetfs-ep0-fc2255305a75

Best regards,
--  
Jing Lin <kayano050408@gmail.com>

