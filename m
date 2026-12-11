From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v10 0/6] ceph: reduce mdsc->mutex contention in the cephfs
 kclient
Date: Fri, 11 Dec 2026 01:54:48 +0100
Message-Id: <20261211-ceph-mdsc-mutex-optimization-v10-0-ce044bae2619@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43RzWrDMAwA4FcpPs/D8m+8095j7OAfZfVYmhCno
 V3pu8/pYA3pwbsIJKRPAl1IxjFhJi+7CxlxTjn1h5IAe9qRsHeHD6QplgLhjGtmQNCAw552MQf
 aHSc80X6YUpe+3VQmqUEjndfeh8aTQgwjtul089/ef/N89J8YpsVcOvYpT/14vh0ww9L3z1UzU
 EatQ+UCCBWEfA1f59w/h74jy6qZrzFVwfiCMWzAG64Nf8DEHWsAKpgoWGQCAKQE2z5gco3xCiY
 L1gYnvJGat/YBU2usqWCqYCYKoZxwEJnfYnqFcVvBdMGk1lboEHy0cYuZPwyAswpmCuYkIhqGj
 IlmizVrTFewpmDKe86txbagW8zesRIqmF0eYAxYb4JslVlj1+v1ByIkJ/ZDAwAA
X-Change-ID: 20260713-ceph-mdsc-mutex-optimization-7e74ab6bbc8b
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796950491; l=4231;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=nvJQCutMCIYWvmnaTCQ/QCAmZhzFS/ZFI262zTfjTM4=;
 b=zMrY0bf9HzEFXN8RyiNm6CWY/qtJVb0eK9IRWBoxkp4bTLiuG7qDTbhF7k7oVGK31/gD00Au9
 R4+gT+7/T4kA6Vr/fdE3NhTHpK3Upnn/rTBkNcDmiu9zVsSyXp/CHS8
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series cuts mdsc->mutex hold times on the request-submit and
reply-handling paths from hundreds to tens of microseconds, mainly by
building MDS request messages without the mutex.

  1. Remove the unused r_sent_on_mseq.
  2. Drop the async unlink inode reference when the request is never
     submitted.
  3. Access oldest_tid with READ_ONCE()/WRITE_ONCE().
  4. Replace the request_tree rbtree with an xarray.
  5. Publish an attempt only where it is queued on the connection,
     under mdsc->mutex.
  6. Build the request message without mdsc->mutex: the dispatch owner
     (CEPH_MDS_R_DISPATCHING) builds it unlocked and queues it only if
     the request still owns that attempt.

Older bugs in the same code, which the stress runs for this series
hit with and without it, are fixed in a separate series.

Concurrent readdir + stat on a 5000-file directory (32 threads),
bpftrace:

                 before         after
  __do_request   354-2327 us    10-68 us    (34x)
  handle_reply   51-416 us     10-32 us    (13x)
  submit_request 89-211 us     10-41 us    (5x)

test_i_caps (aggregate cache test):

  | Test                | Before   | After    | Improvement |
  |---------------------|----------|----------|-------------|
  | stat storm ST       | 692k/s   | 1,420k/s | +105% (2.1x)|
  | stat storm MT       | 722k/s   | 1,373k/s | +90%  (1.9x)|
  | open/close          | 403k/s   | 524k/s   | +30%        |
  | stat hot (cache)    | 353k/s   | 540k/s   | +53%        |
  | readdir             | 877/s    | 832/s    | ~0%         |
  | Total time          | 195s     | 121s     | -38%  (1.6x)|

Testing: vstart clusters with 2-3 active MDSs, MDS failovers, manual
session resets, SIGKILLed waiters, flock interrupts and fsstress, on
PROVE_LOCKING + DEBUG_LIST and KASAN kernels, with delays injected
into the unlocked build and injected replay build failures: no
lockdep, list, refcount or KASAN reports from this series.  Test code:
https://tracker.ceph.com/issues/80086
https://tracker.ceph.com/issues/80084

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v10:
- New patches 1 and 2 (Alex).
- Drop "add wait_list_lock for wait-list serialization": every user
  already held mdsc->mutex.
- New patch 5: oldest_client_tid and the SETFILELOCK wait flag are
  written where the attempt is queued (Alex).
- Patches 4 and 5 of v9 are combined into patch 6 (Alex); it now
  queues an attempt only if it is still admissible, keeps the original
  message for replays of unsafe requests, and makes syncfs, fsync and
  ceph_mdsc_wait_request() wait for the dispatch owner.
- patch 6: an attempt built while a reconnect started is not queued;
  the request waits on s_waiting until the session is open, with the
  rank hint it had, and is woken also when the CLIENT_RECONNECT
  cannot be built; a replay whose build fails is resent once the
  session is open; an async create or unlink returns -EJUKEBOX only on
  its submitter's first dispatch, and a later dispatch waits for the
  session; a forwarded async create whose old session was closed has
  no auth cap left to move.
- Link to v9: https://patch.msgid.link/20261202-ceph-mdsc-mutex-optimization-v9-0-f7719b7c4f57@clyso.com

---
Xiubo Li (6):
      ceph: remove the unused r_sent_on_mseq
      ceph: drop the async unlink inode reference if the request is not submitted
      ceph: use READ_ONCE/WRITE_ONCE for oldest_tid
      ceph: replace the request_tree rbtree with an xarray keyed by r_tid
      ceph: publish a request attempt when it is queued on the connection
      ceph: build MDS request messages without mdsc->mutex

 fs/ceph/Kconfig      |    1 +
 fs/ceph/caps.c       |   20 +-
 fs/ceph/debugfs.c    |    6 +-
 fs/ceph/dir.c        |   11 +
 fs/ceph/locks.c      |   11 +-
 fs/ceph/mds_client.c | 1191 ++++++++++++++++++++++++++++++++++++++++++--------
 fs/ceph/mds_client.h |   80 +++-
 fs/ceph/super.h      |    2 -
 8 files changed, 1111 insertions(+), 211 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20260713-ceph-mdsc-mutex-optimization-7e74ab6bbc8b

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

