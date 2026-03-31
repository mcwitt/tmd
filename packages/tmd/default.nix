{
  addDriverRunpath,
  buildPythonPackage,
  clang-tools,
  cmake,
  cudaPackages,
  eigen,
  hilbertcurve,
  hypothesis,
  jax,
  jaxlib,
  lib,
  matplotlib,
  mdtraj,
  mypy,
  networkx,
  numpy,
  openmm,
  psutil,
  py3Dmol,
  pybind11,
  pytest,
  pytest-cov,
  pytest-resource-usage,
  pytest-xdist,
  pytestCheckHook,
  python,
  rdkit,
  ruff,
  scipy,
  setuptools,
  src,
  cudaSupport ? true,
}:

buildPythonPackage rec {
  pname = "tmd";
  version = "0.3.2";
  inherit src;

  pyproject = true;

  patches = [
    ./0001-adapt-cmake-build.patch
  ];

  postPatch = ''
    substituteInPlace pyproject.toml \
      --replace-fail "cmake==3.24.3; sys_platform == 'linux'" "cmake" \
      --replace-fail "mypy==1.14.1; sys_platform == 'linux'" "mypy"
  '';

  nativeBuildInputs = lib.optionals cudaSupport [
    addDriverRunpath
    cmake
    cudaPackages.cuda_nvcc
    pybind11
  ];

  build-system = [
    mypy
    setuptools
  ];

  buildInputs = lib.optionals cudaSupport [
    cudaPackages.cuda_cccl
    cudaPackages.cuda_cudart
    cudaPackages.libcurand
    eigen
  ];

  dependencies = [
    jax
    jaxlib
    matplotlib
    networkx
    numpy
    openmm
    rdkit
    scipy
  ];

  # setuptools doesn't recognize nixpkgs rdkit because it's missing
  # a dist-info directory
  pythonRemoveDeps = [ "rdkit" ];

  # CMake is invoked by the setuptools build
  dontUseCmakeConfigure = true;

  CMAKE_ARGS = lib.optionals cudaSupport [ "-DCUDA_ARCH=all-major" ];

  # allow extension module to find NVIDIA drivers on NixOS
  postFixup = lib.optionalString cudaSupport ''
    addDriverRunpath $out/${python.sitePackages}/tmd/lib/custom_ops$(${python}/bin/python-config --extension-suffix)
  '';

  nativeCheckInputs = passthru.optional-dependencies.test ++ [
    pytestCheckHook
    pytest-xdist
  ];

  # Ensure we run tests against the installed package and not the
  # build dir so that the compiled extension is available
  preCheck = ''
    rm -r tmd
  '';

  pytestFlagsArray = [
    "--hypothesis-profile=no-deadline"
    "--numprocesses=auto"
    "-m"
    "'nogpu and not nightly'"
  ];

  pythonImportsCheck = [ "tmd" ];

  passthru.optional-dependencies = {
    dev = [
      clang-tools
      mypy
      ruff
    ];

    test = [
      hilbertcurve
      hypothesis
      psutil
      py3Dmol
      pytest
      pytest-cov
      pytest-resource-usage
      pytest-xdist
    ];

    mdtraj = [
      mdtraj
    ];
  };

  meta = {
    description = "A high-performance differentiable molecular dynamics and optimization engine";
    homepage = "https://github.com/badisa/tmd";
    license = lib.licenses.asl20;
  };
}
