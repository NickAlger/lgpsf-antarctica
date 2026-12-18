/* bench: the continental B (PETSc binary), k columns: MatMult column loop vs
 * MatMatMult (MPIAIJ x MPIDense), in the equal-rows layout and in a contiguous
 * nnz-balanced layout (optimal bottleneck split, rows and columns alike).
 * Usage: mpiexec -n P ./bench -f B.petsc -k 64 -reps 3                       */
#include <petscmat.h>

static PetscErrorCode
balanced_nloc (const char *fn, PetscMPIInt P, PetscMPIInt rank, PetscInt *nloc_out)
{
  /* every rank reads the row lengths from the header and computes the same split */
  FILE *f = fopen (fn, "rb");
  int hdr[4]; PetscInt M, i; long long *cs, nz, lo, hi;
  PetscFunctionBeginUser;
  PetscCheck (f, PETSC_COMM_SELF, PETSC_ERR_FILE_OPEN, "open");
  PetscCheck (fread (hdr, 4, 4, f) == 4, PETSC_COMM_SELF, PETSC_ERR_FILE_READ, "hdr");
  for (i = 0; i < 4; i++) { unsigned u = (unsigned) hdr[i]; hdr[i] = (int) __builtin_bswap32 (u); }
  M = hdr[1]; nz = hdr[3];
  PetscCall (PetscMalloc1 (M + 1, &cs)); cs[0] = 0;
  {
    int *rl; PetscCall (PetscMalloc1 (M, &rl));
    PetscCheck (fread (rl, 4, (size_t) M, f) == (size_t) M, PETSC_COMM_SELF, PETSC_ERR_FILE_READ, "rl");
    for (i = 0; i < M; i++) cs[i + 1] = cs[i] + (int) __builtin_bswap32 ((unsigned) rl[i]);
    PetscCall (PetscFree (rl));
  }
  fclose (f);
  /* binary search on the bottleneck cap: greedy fill needs <= P parts */
  lo = nz / P; hi = nz;
  for (i = 0; i < M; i++) if (cs[i + 1] - cs[i] > lo) lo = cs[i + 1] - cs[i];
  lo--;
  while (hi - lo > 1) {
    long long mid = (lo + hi) / 2; PetscInt a = 0; int parts = 0;
    while (a < M && parts <= P) {
      /* largest b with cs[b] - cs[a] <= mid */
      PetscInt l = a, h = M;
      while (l < h) { PetscInt m = (l + h + 1) / 2; if (cs[m] - cs[a] <= mid) l = m; else h = m - 1; }
      a = l; parts++;
    }
    if (parts <= P) hi = mid; else lo = mid;
  }
  {
    PetscInt a = 0, r;
    for (r = 0; r < P; r++) {
      PetscInt l = a, h = M;
      while (l < h) { PetscInt m = (l + h + 1) / 2; if (cs[m] - cs[a] <= hi) l = m; else h = m - 1; }
      if (r == P - 1) l = M;
      if (r == rank) *nloc_out = l - a;
      a = l;
    }
  }
  PetscCall (PetscFree (cs));
  PetscFunctionReturn (PETSC_SUCCESS);
}

static PetscErrorCode
run (const char *fn, PetscInt k, PetscInt reps, PetscBool bal, PetscInt tile)
{
  Mat B, X, Y, Xs, Ys, P = NULL; PetscViewer v; PetscInt M, nloc, j, r, c0;
  PetscMPIInt size, rank; MatInfo info; double nnzl, nnzmax, nnzsum, t, tloop = 1e30, tmm = 1e30;
  PetscFunctionBeginUser;
  PetscCallMPI (MPI_Comm_size (PETSC_COMM_WORLD, &size));
  PetscCallMPI (MPI_Comm_rank (PETSC_COMM_WORLD, &rank));
  PetscCall (MatCreate (PETSC_COMM_WORLD, &B)); PetscCall (MatSetType (B, MATAIJ));
  if (bal) { PetscCall (balanced_nloc (fn, size, rank, &nloc)); PetscCall (MatSetSizes (B, nloc, nloc, PETSC_DETERMINE, PETSC_DETERMINE)); }
  PetscCall (PetscViewerBinaryOpen (PETSC_COMM_WORLD, fn, FILE_MODE_READ, &v));
  PetscCall (MatLoad (B, v)); PetscCall (PetscViewerDestroy (&v));
  PetscCall (MatGetSize (B, &M, NULL)); PetscCall (MatGetLocalSize (B, &nloc, NULL));
  PetscCall (MatGetInfo (B, MAT_LOCAL, &info)); nnzl = info.nz_used;
  PetscCallMPI (MPI_Allreduce (&nnzl, &nnzmax, 1, MPI_DOUBLE, MPI_MAX, PETSC_COMM_WORLD));
  PetscCallMPI (MPI_Allreduce (&nnzl, &nnzsum, 1, MPI_DOUBLE, MPI_SUM, PETSC_COMM_WORLD));
  PetscCall (MatCreateDense (PETSC_COMM_WORLD, nloc, PETSC_DECIDE, M, k, NULL, &X));
  PetscCall (MatCreateDense (PETSC_COMM_WORLD, nloc, PETSC_DECIDE, M, k, NULL, &Y));
  PetscCall (MatSetRandom (X, NULL));
  for (r = 0; r < reps; r++) {        /* (a) the column loop, as lgh_glr_apply_F_block */
    PetscCall (MPI_Barrier (PETSC_COMM_WORLD)); t = MPI_Wtime ();
    for (j = 0; j < k; j++) {
      Vec x, y;
      PetscCall (MatDenseGetColumnVecRead (X, j, &x)); PetscCall (MatDenseGetColumnVecWrite (Y, j, &y));
      PetscCall (MatMult (B, x, y));
      PetscCall (MatDenseRestoreColumnVecWrite (Y, j, &y)); PetscCall (MatDenseRestoreColumnVecRead (X, j, &x));
    }
    PetscCall (MPI_Barrier (PETSC_COMM_WORLD)); tloop = PetscMin (tloop, MPI_Wtime () - t);
  }
  {
    Mat Yref; PetscReal nd, nr;
    PetscCall (MatDuplicate (Y, MAT_COPY_VALUES, &Yref));
    for (r = 0; r < reps; r++) {      /* (b) MatMatMult, tiled over columns */
      PetscCall (MPI_Barrier (PETSC_COMM_WORLD)); t = MPI_Wtime ();
      for (c0 = 0; c0 < k; c0 += tile) {
        PetscInt c1 = PetscMin (k, c0 + tile);
        PetscCall (MatDenseGetSubMatrix (X, PETSC_DECIDE, PETSC_DECIDE, c0, c1, &Xs));
        PetscCall (MatDenseGetSubMatrix (Y, PETSC_DECIDE, PETSC_DECIDE, c0, c1, &Ys));
        PetscCall (MatMatMult (B, Xs, MAT_INITIAL_MATRIX, PETSC_DEFAULT, &P));
        PetscCall (MatCopy (P, Ys, SAME_NONZERO_PATTERN)); PetscCall (MatDestroy (&P));
        PetscCall (MatDenseRestoreSubMatrix (Y, &Ys)); PetscCall (MatDenseRestoreSubMatrix (X, &Xs));
      }
      PetscCall (MPI_Barrier (PETSC_COMM_WORLD)); tmm = PetscMin (tmm, MPI_Wtime () - t);
    }
    PetscCall (MatAXPY (Yref, -1.0, Y, SAME_NONZERO_PATTERN));
    PetscCall (MatNorm (Yref, NORM_FROBENIUS, &nd)); PetscCall (MatNorm (Y, NORM_FROBENIUS, &nr));
    PetscCall (PetscPrintf (PETSC_COMM_WORLD,
      "P %d %-9s k %4d tile %4d | nnz max/mean %5.2f | loop %7.3f s (%.2f ns/nnz/col, heaviest rank) | matmat %7.3f s (%.2f ns) | speedup %.2f | rel diff %.1e\n",
      size, bal ? "balanced" : "equal-row", (int) k, (int) tile, nnzmax / (nnzsum / size), tloop, 1e9 * tloop / (nnzmax * k),
      tmm, 1e9 * tmm / (nnzmax * k), tloop / tmm, (double) (nd / nr)));
    PetscCall (MatDestroy (&Yref));
  }
  PetscCall (MatDestroy (&X)); PetscCall (MatDestroy (&Y)); PetscCall (MatDestroy (&B));
  PetscFunctionReturn (PETSC_SUCCESS);
}

int
main (int argc, char **argv)
{
  char fn[PETSC_MAX_PATH_LEN]; PetscInt k = 64, reps = 3, tile = 64; PetscBool flg;
  PetscCall (PetscInitialize (&argc, &argv, NULL, NULL));
  PetscCall (PetscOptionsGetString (NULL, NULL, "-f", fn, sizeof (fn), &flg));
  PetscCall (PetscOptionsGetInt (NULL, NULL, "-k", &k, NULL));
  PetscCall (PetscOptionsGetInt (NULL, NULL, "-reps", &reps, NULL));
  PetscCall (PetscOptionsGetInt (NULL, NULL, "-tile", &tile, NULL));
  PetscCall (run (fn, k, reps, PETSC_FALSE, tile));
  PetscCall (run (fn, k, reps, PETSC_TRUE, tile));
  PetscCall (PetscFinalize ());
  return 0;
}
