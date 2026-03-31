{
  lib,
  buildPythonPackage,
  fetchPypi,
  setuptools,
  wheel,
  numpy,
}:

buildPythonPackage rec {
  pname = "hilbertcurve";
  version = "1.0.5";
  pyproject = true;

  src = fetchPypi {
    inherit pname version;
    hash = "sha256-rvwAhZyc3v7h5TtyLDOyCRr6GKYIp+7cfuKs2/Yv6zY=";
  };

  build-system = [
    setuptools
    wheel
  ];

  dependencies = [
    numpy
  ];

  pythonImportsCheck = [ "hilbertcurve" ];

  meta = {
    description = "Construct Hilbert Curves";
    homepage = "https://pypi.org/project/hilbertcurve/";
    license = lib.licenses.mit;
  };
}
