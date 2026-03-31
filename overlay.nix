{ tmdSrc }:
final: prev: {
  pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
    (
      pyFinal: pyPrev:
      let
        inherit (pyFinal) callPackage;
      in
      {
        hilbertcurve = callPackage ./packages/hilbertcurve { };
        py3Dmol = callPackage ./packages/py3Dmol { };
        pytest-resource-usage = callPackage ./packages/pytest-resource-usage { };
        tmd = callPackage ./packages/tmd {
          src = tmdSrc;
          cudaSupport = final.stdenv.isLinux;
        };
      }
    )
  ];
}
