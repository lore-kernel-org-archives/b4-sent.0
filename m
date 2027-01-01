From: Alex Ainscow <aainscow@uk.ibm.com>
Subject: [PATCH v4 00/30] libceph: EC direct reads, pool migration and EC
 pools over zones
Date: Fri, 01 Jan 2027 18:19:27 +0000
Message-Id: <20270101-libceph-ec-direct-reads-pool-migration-v4-0-21712ffd582b@uk.ibm.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/42Py26DMBBFfwV53YnwA4JZ5T+qLjxmSNyEmNqAW
 kX8ex2I2lTdsLzW+Jx7byxScBRZnd1YoMlF568pqJeM2ZO5HglckzITuSi5yCu4OLTUn4AsNC6
 QHSCQaSL03l+gc8dghoQAI6wo9ij3VkmWYH2g1n0uote3NccR39P/O/1xEehjTA2G9ey3QJ2te
 q5/9Gjs2bctjFe8eHuG3oyRoFW6kLJERVLX0yJGk96t7zo31FlblCW3lTC5luxe4+Ti4MPXMn/
 ii/WxVG9dOnHIoSqKUmhjkGt+GM87h90uSRfHJJ64gm/misRVDeUWFbaS/nPlM1ds5srENXkjC
 I0q0f7lzvP8DbgzcsQUAgAA
X-Change-ID: 20261208-libceph-ec-direct-reads-pool-migration-a2c257b37c43
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, 
 Alejandro Pacheco <ale@alepacheco.dev>, 
 Daolong Zhang <dlzhangak@isoftstone.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798827587; l=34417;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=TE7+bWCAtAaaW8OG/KDkbndr4lsZq2+7uLL3rABMx7Q=;
 b=B+s8RWLAS497WRJAwDmcltsRA5vm6PixCMgH1HsI9EidT23m1hlZVLTau1jiyvq7ebs7qZCda
 6pAHZp7RxonByAm8GxZnnq2Tw8FfiL0tnv3hZuKQpLhdJOdvFVmGuxg
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series brings three Ceph server features to libceph, following
what the userspace client (Objecter) does for each:

 - EC direct reads: a read of an optimized erasure-coded pool goes
   straight to the shard that holds the data, and a read of several
   chunks is split across the shards, instead of every read going
   through the primary.
 - Pool migration: a pool can be migrated to another pool while it is
   in use; the client follows the OSDs' redirects and the migration's
   progress, so reads, writes and watches reach the right pool during
   and after the move.
 - Erasure-coded pools over zones: with read_from_replica=localize and
   crush_location, direct reads stay within the client's zone.

The Ceph design documents for these features:

  EC direct reads:
    https://docs.ceph.com/en/latest/dev/osd_internals/erasure_coding/direct_reads/
  Pool migration:
    https://docs.ceph.com/en/latest/dev/pool-migration-design/
  Erasure-coded pools over zones (EC stretch cluster):
    https://docs.ceph.com/en/latest/dev/osd_internals/erasure_coding/ec_stretch_cluster/

Changes in v4
-------------

 - Patch 12: a write whose reply was lost is no longer applied a second
   time in a migration's target in two cases that Xiubo Li found in v3:
   the primary of its PG changes before the migration, with every
   osdmap in one message, and the pool is migrated a second time while
   the client has the first pool of the chain mapped.  v3 went by the
   epoch in which the monitors have requests sent again, which the
   client doesn't look at in the first case, and which is set for
   another pool in the second.  v4 doesn't use the epoch for this: when
   a new osdmap makes a source of the pool that a write was last sent
   to, the write goes to that very pool until it has answered or
   redirected it.  That also fixes two more cases: the pool is migrated
   twice while the reply is lost, and the client sees the osdmaps while
   the second migration is still running, when v3 sent the write to the
   latest source and only the older one has it in its log; and a PG
   finishes before its pool does, an epoch in which the monitors don't
   have requests sent again.
 - Patch 12: later writes to an object, and the registration of a watch
   on it, no longer overtake a write that is waiting for the source's
   answer.  They went straight to the target, in v3 too, where an OSD
   that checks the order of a client's writes (osd_debug_op_order, set
   in teuthology) then aborts with "out of order op".  Now they go to
   the source behind that write, which redirects them in order.
 - Rebased on ceph-client testing f5661c82a093, which no longer has the
   change that allowed several watch pings in flight.  Patch 12 is
   adapted to that: a watch that is registered again cancels its ping,
   which could otherwise make the registration follow it to the source.
 - Patch 21: the sub-reads of a split read carry the abort context of
   the read, new in testing, so that "rbd unmap -o full-force" ends a
   split read that no OSD answers.
 - Patch 13 has the new name of a field that patch 12 adds.  No other
   patch has changed; some differ in context.
 - The prerequisite is now v3 of "libceph: don't send a paused request
   when a backoff is lifted", in which no watch or lock request waits
   for a full pool (Xiubo Li).
 - Link to v3: https://lore.kernel.org/r/20261222-libceph-ec-direct-reads-pool-migration-v3-0-a0d2eba46bc1@uk.ibm.com

Changes in v3
-------------

 - Patch 12: a watch or a notify follows a pool migration again.  v2
   kept, in a request's target, that a write must go to the migration's
   source until the source has answered or redirected it, and cleared
   that for the request the source redirected.  A linger request's
   target was marked too and nothing cleared it, so a watch stayed
   linked to the source: every ping was redirected, and a new interval
   of its PG in the target was not followed, which rbd reports as
   "encountered watch error: -110".  A linger request is registered
   again wherever it is sent, so its target is no longer marked (Xiubo
   Li).
 - Reviewed-by and Tested-by from Xiubo Li on every patch but 12.
 - The teuthology jobs that migrate a pool had not migrated one: see
   "Testing of v3".
 - Link to v2: https://lore.kernel.org/r/20261221-libceph-ec-direct-reads-pool-migration-v2-0-4de0cb4bf3e1@uk.ibm.com

Changes in v2
-------------

 - Rebased onto the current testing branch, which has v2 of the revoke
   fixes and Xiubo Li's re-targeting of requests on PG merges.  Patches
   3, 5, 10, 19 and 20 changed in context only.
 - A new prerequisite, "libceph: don't send a paused request when a
   backoff is lifted", posted on its own: Alex Markuze found that an
   OSD lifting a backoff sends a write held by a pause or a full pool
   anyway, in mainline too.  Patch 2 relies on it.
 - Patch 12: a write that its pool has sent again keeps going to the
   migration's source until the source has answered or redirected it.
   v1 sent it there only in the epoch that had it sent again, which can
   come in one osdmap message with later ones, or be skipped by a full
   map; the target then applied a delete a second time (Alex Markuze).
   Patch 13 clears that on the source's answer.
 - Patch 21: sparse_read_overflows(), new in testing, skips the packed
   sub-reads of a split sparse read, whose buffer holds the shard's part
   of the range only (Xiubo Li).  A split read that the client's
   requests are aborted under after its last sub-read has answered, but
   before it has completed, fails with the abort's error too; v1
   completed it from the sub-reads' replies (Alex Markuze).
 - New patches 25 to 28, for files and images on a migrated pool: CephFS
   fails a write() with -ENOSPC up front when the migration target is
   full; the layout xattrs and an rbd device's parent name the pool by
   its name rather than its stub's; the layout and data location ioctls
   follow the migration.
 - New patch 30 advertises SERVER_PACIFIC and SERVER_QUINCY.
 - ceph PR 73794, which defines bit 54 as patch 29 advertises it, and
   ceph PR 72783 are merged.
 - Link to v1: https://lore.kernel.org/r/20261209-libceph-ec-direct-reads-pool-migration-v1-0-855629aab191@uk.ibm.com

The series advertises feature bits that libceph doesn't today:
OSD_STRETCH_ZONES (bit 54), which the cluster uses to give a client
these features, and SERVER_OCTOPUS, which bit 54's feature incarnation
requires (patch 29), and SERVER_PACIFIC and SERVER_QUINCY (patch 30).
SERVER_REEF through SERVER_UMBRELLA come with CRUSH MSR support, which
a cluster requires of its clients once it uses an MSR rule, in a
separate series ("libceph: support pg_upmap_primaries and CRUSH MSR
rules") that applies on top of this one, so that the release bits
libceph advertises stay in release order.  With both, a cluster that
requires Umbrella clients takes this one.

The first five patches fix or change mainline behaviour that the
features rely on, and can be taken on their own.

 1: libceph: check for a new interval for a read sent to a replica
    A read sent to a replica is re-sent on a new interval only if its
    acting set changed, but the OSDs drop it on any new interval: a read
    in flight when, for example, min_size changes hangs.  Since v5.8
    (117d96a04f00).
 2: libceph: hold a write while the pool it is sent to is full
    Three of the four checks looked only at the pool a write was made
    for, not the one it is sent to (a cache tier, later a migration
    target): a write to a full tier was sent anyway, and not failed with
    -ENOSPC under abort_on_full.  It relies on "libceph: don't send a
    paused request when a backoff is lifted" for a fifth sender, which
    ignored the pause altogether.
 3: libceph: treat a change of a pool's peering CRUSH rules as a new interval
    Decodes pg_pool_t up to v31, so that "ceph osd pool stretch set" and
    "unset" are the new interval they are on the OSDs.
 4: libceph: decode a pool's tiering and dedup tier
 5: libceph: read from the primary of a tier, a pool with tiers or a dedup pool
    As Objecter does since ceph commit 52c64257587.  Since v5.8
    (117d96a04f00).

Pool format and primary-first pg_temp (patches 6 to 10).  The
definitions of the feature bits up to SERVER_UMBRELLA, pg_pool_t v32 to
v34, and the order in which the monitors store the pg_temp of an
optimized EC pool.

 6: libceph: define SERVER_OCTOPUS through SERVER_UMBRELLA feature bits
    Definitions only, with the old meanings of bits 31, 50, 52, 53 and
    54 retired.  SERVER_OCTOPUS is advertised by patch 29,
    SERVER_PACIFIC and SERVER_QUINCY by patch 30, and the later releases
    by the CRUSH MSR series.
 7: libceph: decode pg_pool_t v32 and v33
 8: libceph: decode pg_pool_t v34
 9: libceph: undo the primary-first pg_temp order of optimized EC pools
10: libceph: treat enabling EC optimizations on a pool as a new interval

Pool migration (patches 11 to 15).

11: libceph: decode the migration watermark of a redirect reply
12: libceph: follow pool migrations
13: libceph: keep the migration watermarks of redirected requests
14: libceph: show pool migrations in debugfs
15: libceph: move linger requests on a pool migration redirect

EC direct reads (patches 16 to 21).

16: libceph: add GET_INTERNAL_VERSIONS_V2 op and EC direct read flags
17: libceph: let a reply carry data for more than one op
18: ceph: read from the primary when the object version is needed
19: libceph: support for EC direct reads
20: libceph: support one-shot requests to a given shard
21: libceph: split EC direct reads across shards

Zones and older OSDs (patches 22 to 24).

22: libceph: decode pg_pool_t v35
23: libceph: support for EC direct reads in pools over zones
24: libceph: stop attempting EC split reads against pre-V2 OSDs

Files and images on a migrated pool (patches 25 to 28).

25: libceph: count a migration target's full flags in ceph_pg_pool_flags()
26: libceph: name a migrated pool's stub by the pool that holds its data
27: libceph: look up a pool migration chain's root and an object's current PG
28: ceph: follow pool migrations in the layout and data location ioctls

The feature bits (patches 29 and 30).

29: libceph: advertise SERVER_OCTOPUS and OSD_STRETCH_ZONES
30: libceph: advertise SERVER_PACIFIC and SERVER_QUINCY

How the features work
---------------------

EC direct reads.  With read_from_replica=balance (or localize), a read
within one chunk of an optimized EC pool is sent to the shard that holds
it, flagged CEPH_OSD_FLAG_EC_DIRECT_READ.  If that shard cannot serve
it, the OSD fails it with -EAGAIN and it is sent to the primary, as
replica reads already are.  A read of several chunks is split into one
sub-read per data shard.  Each sub-read also fetches the shard's object
versions with GET_INTERNAL_VERSIONS_V2, and the pieces are put together
only if every shard has a version consistent with the others, so a write
that races the sub-reads is detected.  Otherwise, or if any sub-read
fails, the whole read is sent to the primary.  A split read goes back to
the primary only once all of its sub-reads have answered, as in
Objecter.  A split read that is aborted before it has completed, also
once all of its sub-reads have answered, or whose sub-reads time out,
fails with that error.  Sparse reads (CephFS under sparseread, and
encrypted files) are split too: each shard's extents are checked and
merged into the request's extent map, and any inconsistency sends the
read to the primary.

No released Ceph version, Umbrella included, gives this client EC direct
reads without further changes on the server or in the client: they need
ceph PR 73794 and GET_INTERNAL_VERSIONS_V2, which are only in main.
Against Umbrella and older OSDs the client reads through the primary, as
it does today.  A later series could fall back on
GET_INTERNAL_VERSIONS_V1 for Umbrella OSDs, once the client advertises
SERVER_UMBRELLA, as it does with the CRUSH MSR series.

Against OSDs without GET_INTERNAL_VERSIONS_V2, the first split read
that one of them rejects falls back to the primary, and split reads
stop for the life of the client instance (patch 24), so a new mount or
map tries again after the cluster is upgraded.  Reads of a single chunk
carry no version op and keep working.

Pool migration.  libceph decodes the migration fields of pg_pool_t and
the watermark of a redirect reply, and sends a request for an object
that has moved to the migration's target.  When a redirect moves a PG's
watermark, the requests in flight for the objects it passed are sent
again to the target, in the order they were first sent and with their
request ids, whichever OSD they were on: the source may have applied one
whose reply is still to come, and the target recognises it.  A write in
flight to a pool that a new osdmap makes a source goes back to that pool
although its PG has migrated, until the pool has answered it from its
log or redirected it: it may have applied the write, and the target
cannot tell if the write deleted the object.  Later writes to the object
follow it there, so that they stay in order.  Watches are
moved on a redirect.  A write for a migrated object waits while the
target is full, as for the base pool, and CephFS fails a write() with
-ENOSPC up front then (patch 25).  After a migration the pool's name and
data belong to the target, and the source keeps its id as a stub, which
CephFS layouts and RBD clone parents still name: the layout xattrs and
an rbd device's parent show the pool's name for it (patch 26), and the
layout and data location ioctls map objects in the pool that holds them
and accept the target's id (patches 27 and 28).

Zones.  An optimized EC pool in a stretch cluster can place its shards
per zone (pg_pool_t v35, num_zones).  read_from_replica=localize keeps
direct reads in the client's zone; balance uses all zones.  A pool
whose size is not a multiple of its number of zones is taken as a
single zone rather than failing the decode of the whole osdmap.

Dependencies
------------

The series is against the ceph-client testing branch, which has v2 of
the revoke fixes ("libceph: fix receiving a reply that is revoked or
finished elsewhere") that the series needs at run time: split reads give
up sub-read replies part-way through on ordinary osdmap changes, and
every sub-read reply goes through the sparse read path, which makes the
bugs those patches fix easy to hit.  It is on top of v3 of "libceph:
don't send a paused request when a backoff is lifted", two patches
posted on their own for stable, which patch 2 relies on.

On the server side:

 - Patch 29 advertises bit 54 (OSD_STRETCH_ZONES, also known as
   POOL_MIGRATION, in feature incarnation 4) in the form defined by
   ceph PR 73794, merged into Ceph main.  With it, once the cluster's
   require_osd_release is raised to the release that carries it, this
   client gets pg_pool_t v35, and the OSDs allow it EC direct reads and
   stop correcting the EC shard it names; the epoch of that change makes
   clients resend their requests to optimized EC pools.  Until then, it
   gets an older pg_pool_t with no split-read flag and no migration
   fields, and reads through the primary.
 - EC direct reads need ceph PRs 72016 and 72651 and the
   GET_INTERNAL_VERSIONS_V2 op, all in Ceph main.
 - Pool migration needs ceph PR 69112 (merged).  Reads from replicas
   and shards during a migration rely on ceph PR 72783 (merged):
   without it, a replica can serve an object that has already moved.
 - Patch 28 lets a layout name the pool that a migration moved the data
   to, and leaves it to the MDS, which takes it with Ceph's follow-on
   fixes to pool migration (not merged yet); an MDS without them refuses
   it with -EINVAL, as for any pool it doesn't list.
 - Zones need ceph PR 72643 (merged).
 - Sparse reads of an EC pool through the primary report a hole as data
   until ceph PR 71288 (under review), as in mainline today.  Encrypted
   CephFS on an EC pool needs that PR.

Not included: splitting a large read across the replicas of a
replicated pool, which Objecter also does.  read_from_replica on a
replicated pool still sends each read to one replica.

Testing
-------

Testing of v4.  The builds and the KUnit tests were run on the current
testing branch, f5661c82a093.  The regression tests were run on
215765260c84, before the rebase and the change to patch 21; the others
on 053f1aedbe7b, also without the change for the watch's ping:

 - The order of writes: an rbd image with its header on a pool that
   migrates, and its exclusive lock changing hands between the guest and
   a librbd client many times a second, on OSDs with osd_debug_op_order
   set.  Without the change an OSD aborted in 4 of 5 runs, with it in
   none of 20.  In 5 of the last 10 of these, a lock request was seen
   waiting at the source when the migration ended.
 - 12 runs against Ceph main with a migration stopped while a PG is
   half moved: no OSD aborted.  One run failed, on a write that the OSD
   held for as long as the test held the migration
   (https://tracker.ceph.com/issues/83651).
 - Ceph PR 74952 (not merged) makes pool migrations no longer have
   requests sent again.  A write whose reply is lost is applied once
   there too.
 - Each patch builds with W=1, with gcc, with clang and for i386.
   KUnit tests of libceph (not posted yet) pass, 118 of 118, also with
   KASAN; one of them has a lost reply in four such cases and fails on
   v3 in each, and one aborts one of two rbd devices' split reads and
   fails without the change to patch 21.
 - On a cluster built from Ceph main, with a debug patch that drops the
   reply to a delete and another client writing the object again after
   the migration: with v3 the delete was applied a second time and
   removed that client's object in both of Xiubo's cases and with a
   second migration still running.  With v4 the object stays in all
   three, and also when both migrations have finished, with a single
   migration, and in the test for a write whose reply is lost.
 - Regression tests of v4 on top of v3 of the prerequisite, against
   Ceph main and a build of Ceph with ceph PR 73794: the eleven tests v3
   had, among them reads, full pools and CephFS across migrations, stale
   reads from replicas after one, forced unmounts, and EC direct and
   split reads.  All pass.
 - Teuthology, on the Ceph lab's test nodes, with the CRUSH MSR series on
   top, against Ceph main: the 26 jobs that v3 passed, with the suites
   corrected as described under "Testing of v3": migration-thrash,
   fsx-migration, linger-migration, direct-read-errors, krbd/msr and
   krbd/thrash with a new workload that checks which pool a watch is
   linked to.  24 pass.  One failed on a warning about slow requests,
   the oldest from one OSD to another, and passed when repeated.  In one
   fsx job the migration stopped because of the OSD bug below; the four
   fsx jobs all pass when repeated.
 - The migration that stopped for good in one fsx job, left open in v3,
   is an OSD bug: the OSDs' client message limits also hold back copies
   between OSDs (https://tracker.ceph.com/issues/85510).

Testing of v3:

 - Patches 12 to 30 build with W=1, with gcc and clang, and for i386.
   The KUnit tests (103, also with KASAN) pass.
 - A new test of watches after a pool migration, on v2 and on v3 with
   debug output added, against Ceph main and against a Ceph build with
   pool migration's follow-on fixes.  Six images are mapped and their
   pool is migrated to the end.  On v2, all six watches stayed
   linked to the pool the client had mapped, the idle client was given
   a redirect for each of its 24 pings in 20 seconds, and marking down
   the primary of a header's PG in the pool that holds the data gave
   four "encountered watch error: -110"; a resize still reached the
   client, through the redirect.
   On v3, all six are linked to the pool that holds the data, 24 pings
   brought no redirect, and there was no watch error.
 - The same with one image over four migrations in a row:
   on v2 the watch stays on the first pool through all four, every
   ping redirected; on v3 it is linked to the new pool after each, with
   no redirect while the client is idle and no watch error.
 - The migration tests of v2 on v3 (a pool migrated under I/O, a full
   target pool, the write whose reply is lost with the force-resend
   epoch in one osdmap message with later ones, the write held by a
   pause when a backoff is lifted, the tests of patches 25 to 28):
   all 11 pass.
 - A correction to the teuthology results given for v1 and v2. The jobs
   that migrate a pool under the kernel client (fsx-migration,
   migration-thrash, linger-migration, and the pool migration task of
   direct-read-errors) did not migrate one. Pool migration is an
   experimental feature in Ceph and the suites did not enable it; the
   monitors refused every migrate command, and the workunits ignored
   that. Those results stand for what the jobs did run (fsx on an EC
   data pool under monitor thrashing, OSD map gaps and messenger
   failures; EC direct and split reads under OSD thrashing; resizes of
   a mapped image), not for pool migration, which until now had been
   tested on local clusters only. A fix to the suites, which will be
   added to ceph PR 74403, enables the feature, fails a job whose pool
   does not migrate, and checks which pool a watch is linked to after
   the migrations. With the jobs fixed, pools migrate under v2's kernel
   there: under fsx (10 to 13 migrations a job alone, with messenger
   failures and with OSD thrashing, 4 with monitor thrashing), under
   OSD thrashing (5) and in both direct-read-errors jobs (5 each), with
   no wrong data. Three of those jobs were marked failed at first, none
   by the client: two for the cluster's own POOL_MIGRATION health
   warning, now ignored, and one because "rbd unmap" gave up on a
   device that udev was reading while the monitors had no quorum; it
   passes with shorter monitor outages. In one more fsx job a migration
   stopped for good, with two copies between OSDs that never finished
   and the client's reads waiting behind them; that is still being
   looked into. The watch jobs fail on v2, as they should: the watch
   stays on the old pool. v3 has not run there yet.

The tests of v2 and v1, below, still hold for the patches that v3
leaves unchanged, apart from that correction.

Testing of v2:

 - Each patch builds with W=1, with gcc and clang, and for i386; sparse
   reports nothing new.
 - v2 with debug output added, against Ceph main and against a Ceph
   build with pool migration's follow-on fixes: the functional tests
   (RBD and CephFS on optimized EC and replicated pools with
   read_from_replica=balance, sparse reads, split reads racing writes,
   a split read cancelled while its OSDs are frozen), the compatibility
   runs (the release the cluster takes the client for; RBD on
   replicated, EC and optimized EC pools over msgr2 and msgr1, with and
   without read_from_replica; CephFS on an EC pool; a pool migrated
   under I/O), and the tests of patches 25 to 28: all pass.
 - New tests from the review of v1.  A write in flight to a migrating
   PG whose reply is lost, with the force-resend epoch delivered in one
   osdmap message with ten later ones: without the change to patch 12
   the delete was applied again in the target, removing an object that
   another client had written there since; with it the source answered
   it.  A write held by "ceph osd set pause" while an OSD lifts a
   backoff: sent and applied during the pause on testing and on v2
   without the prerequisite patch, held until the pause was lifted with
   it.  "umount -f" of a second CephFS mount under EC direct and split
   reads, 140 times, with 14,093 split reads in the forced mounts: no
   read failed or returned wrong data, and no KASAN or SLUB reports.
   With a test-only delay between a split read's last sub-read reply and
   its completion, forced unmounts caught 134 split reads there without
   the change to patch 21: the 10 whose sub-reads had all succeeded
   completed with their data, and the other 124 failed with -EIO.  With
   it, all 140 caught failed with -EIO.
 - Teuthology, on the Ceph lab's test nodes, with v2 and the
   prerequisite patch, and the CRUSH MSR series on top, against Ceph
   main: krbd/msr 2 of 2, a third of krbd/thrash 12 of 12 (one job
   passed on its third run; it had failed twice outside the kernel
   client, once when the test framework's host ran out of disk space
   and once when an OSD crashed on a userspace client's resent writes),
   and new jobs, now in ceph PR 74403: a workload that checks that
   writes issued under "ceph osd set pause" end only after it is lifted,
   under the backoff thrashers, 2 of 2; fsx on an image whose EC data
   pool migrates, under monitor thrashing, OSD map gaps and messenger
   failures, 4 of 4; forced unmounts of kcephfs readers on an EC pool
   under OSD thrashing, 1 of 1.

Testing of v1:

All local runs used KVM guests with debug kernels (KASAN, lockdep),
against clusters built from Ceph Reef, Squid, Tentacle, Umbrella and
main, and from main with ceph PR 73794.  Some runs used an earlier
revision of the series, or kernels with follow-on patches on top (CRUSH
MSR support and later release feature bits, to be posted separately);
each item says which.

 - Each patch builds with W=1, and the series also for i386.  KUnit
   tests, kept on a separate branch and not part of this series (100
   tests, also run with KASAN), cover the interval checks, peering CRUSH
   rules and zone changes, a full target pool, tiered and dedup pools,
   pools not made of equal zones, the resends on a migration redirect
   and to a migration's source, split reads during a migration, the
   assembly of split reads and of their extent maps, malformed shard
   extent maps, and aborted and timed-out split reads.  Each fails
   without the code it covers.
 - Compatibility, on an earlier revision: RBD and CephFS on replicated,
   EC and optimized EC pools, over msgr1 and msgr2, with and without
   read_from_replica, against every release above, and a pool migrated
   under I/O against main with ceph PR 73794.  All pass.  EC direct and
   split reads were taken against the PR 73794 build, and the client
   read through the primary against the others.
   Rolling upgrades under krbd and CephFS I/O (Reef to Squid, Squid to
   Tentacle, Tentacle to Umbrella, Umbrella and Tentacle to main) pass.
 - Primary-first pg_temp (patch 9), on this revision's code with debug
   output added: an optimized EC pool (2+1 and 4+2, 64 PGs) with one or
   two OSDs down, so that 16 to 21 PGs have their primary on a shard
   other than the first.  Against main with ceph PR 73794 the series
   passes; without patch 9 the first write to such a PG hangs.  The same
   with the cluster's switch to the new pool format under I/O: the
   client moves from pg_pool_t v29 to v35 at that epoch with no failed
   or timed-out request, and without patch 9 its requests hang after the
   switch.  Against the released versions, which give this client v29 or
   v30, it passes with and without patch 9.
 - Interval changes (patches 1 and 3), on an earlier revision: min_size
   and "ceph osd pool stretch set/unset" changed 16 times under
   read_from_replica=balance, about 3,900 reads each, on a replicated
   pool and, for min_size, on an optimized EC pool with direct and split
   reads: no read hangs.  Without the series, 3 to 5 reads per run ran
   into osd_request_timeout.
 - Pool migration, on an earlier revision: a replicated and an
   optimized EC pool migrated under a write and read-back loop with
   read_from_replica=balance, 40 of 40 cycles each, no wrong data, and
   direct and split reads carried on during the migration.  With only
   the migration target full, writes waited and went on when the quota
   was lifted; with abort_on_full they failed with ENOSPC.  With
   replicas held behind and another client overwriting each object as
   it moved: no stale read against a server with ceph PR 72783, 8 stale
   reads in 16 objects against one without it.
 - Split reads racing writes, on an earlier revision: 200 split reads,
   none torn, 71 fell back to the primary; no kmemleak report.
 - Sparse reads, on an earlier revision: an encrypted CephFS file with
   a hole on an optimized EC 2+1 pool, read through the primary, from
   one shard and split.  The direct and split reads are right on every
   server; through the primary, reads inside the hole are right only
   with ceph PR 71288.
 - Teuthology, on the Ceph lab's test nodes, with kernels carrying this
   series and the follow-on patches: krbd/basic 12 of 12,
   krbd/thrash 10 of 12 (the 2 failures, an object map check in
   diff_continuous, also occur with the testing kernel), and the
   kernel-client jobs of fs:workload 8 of 8.
 - New teuthology suites for these features are in ceph PR 74403: a
   pool migration thrasher (migration-thrash, fsx-migration),
   watches across a migration (linger-migration), EC pools over zones
   (zoned, zoned-replica, fsx-stretch), direct-read error paths
   (direct-read-errors), and krbd/thrash and kcephfs with EC data pools
   and read_from_replica.  Their workunits measure that direct and split
   reads were actually taken, through a debugfs counter that is kept on
   a test branch and is not part of this series.  They ran on the Ceph
   lab's test nodes on 8 and 9 December with this revision of the
   series, on top of v1 of the revoke fixes, against main with ceph PR
   73794.  All passed (migration-thrash, fsx-migration, zoned,
   zoned-replica, fsx-stretch, fsx-ec and kcephfs-ec 1 of 1,
   linger-migration 2 of 2, direct-read-errors 8 of 8), except
   xfstests-ec, which failed 12 of 309 tests, the same 12 that krbd's
   xfstests job fails with the testing kernel on a replicated image, and
   krbd/thrash at 25 of 32, the 7 failures being the diff_continuous
   object map check.  The counters showed, for example, 354 direct and
   111 split reads in a two-zone pool, 1,376 direct and 688 split reads
   under the migration thrasher, and 55,104 direct and 27,552 split
   reads under kcephfs-ec.  An earlier revision ran the same suites on
   25 and 26 November.

Not covered by a cluster test, only by KUnit: the order of requests
re-sent from several OSDs on a migration redirect, pools whose size is
not a multiple of their zones, a change of a pool's number of zones,
reads of tiered and dedup pools, and a peering CRUSH rule change under
EC direct reads (the monitors refuse "ceph osd pool stretch set" on an
EC pool).

The patches were written with Claude Code, an AI coding assistant,
porting Objecter's handling of these features to libceph.  It also
wrote their descriptions and the tests, and ran the tests above.

---
Alex Ainscow (30):
      libceph: check for a new interval for a read sent to a replica
      libceph: hold a write while the pool it is sent to is full
      libceph: treat a change of a pool's peering CRUSH rules as a new interval
      libceph: decode a pool's tiering and dedup tier
      libceph: read from the primary of a tier, a pool with tiers or a dedup pool
      libceph: define SERVER_OCTOPUS through SERVER_UMBRELLA feature bits
      libceph: decode pg_pool_t v32 and v33
      libceph: decode pg_pool_t v34
      libceph: undo the primary-first pg_temp order of optimized EC pools
      libceph: treat enabling EC optimizations on a pool as a new interval
      libceph: decode the migration watermark of a redirect reply
      libceph: follow pool migrations
      libceph: keep the migration watermarks of redirected requests
      libceph: show pool migrations in debugfs
      libceph: move linger requests on a pool migration redirect
      libceph: add GET_INTERNAL_VERSIONS_V2 op and EC direct read flags
      libceph: let a reply carry data for more than one op
      ceph: read from the primary when the object version is needed
      libceph: support for EC direct reads
      libceph: support one-shot requests to a given shard
      libceph: split EC direct reads across shards
      libceph: decode pg_pool_t v35
      libceph: support for EC direct reads in pools over zones
      libceph: stop attempting EC split reads against pre-V2 OSDs
      libceph: count a migration target's full flags in ceph_pg_pool_flags()
      libceph: name a migrated pool's stub by the pool that holds its data
      libceph: look up a pool migration chain's root and an object's current PG
      ceph: follow pool migrations in the layout and data location ioctls
      libceph: advertise SERVER_OCTOPUS and OSD_STRETCH_ZONES
      libceph: advertise SERVER_PACIFIC and SERVER_QUINCY

 fs/ceph/file.c                     |    9 +
 fs/ceph/ioctl.c                    |   32 +-
 include/linux/ceph/ceph_features.h |   24 +-
 include/linux/ceph/decode.h        |   20 +
 include/linux/ceph/osd_client.h    |   34 +
 include/linux/ceph/osdmap.h        |   68 ++
 include/linux/ceph/rados.h         |    7 +
 net/ceph/debugfs.c                 |   11 +
 net/ceph/osd_client.c              | 2158 ++++++++++++++++++++++++++++++++++--
 net/ceph/osdmap.c                  |  425 ++++++-
 10 files changed, 2674 insertions(+), 114 deletions(-)
---
base-commit: f5661c82a09311edac82bf05f08d74b188e8fc2f
change-id: 20261208-libceph-ec-direct-reads-pool-migration-a2c257b37c43
prerequisite-change-id: 20261219-libceph-backoff-unblock-pause-f495336b4e39:v3
prerequisite-patch-id: 9af9dc43252d00b8ed6ff113b536bee043577f92
prerequisite-patch-id: 3758d5b63d74abfa4d62e6271810ece610ca5f43

Best regards,
--  
Alex Ainscow <aainscow@uk.ibm.com>

