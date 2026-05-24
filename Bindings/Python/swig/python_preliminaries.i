
/*
For consistency with the rest of the API, we use camel-case for variable names.
This breaks Python PEP 8 convention, but allows us to be consistent within our
own project.
*/

/** The following line produces legacy documentation in python wrapper, replaced with -doxygen in swig 4.0+ */
//%feature("autodoc", "3");

// Make sure clone does not leak memory
%newobject *::clone;

%apply double { long double };

/* This file is for creation/handling of arrays */
%include "std_carray.i";

/* This interface file is for better handling of pointers and references */
%include "typemaps.i"
%include "std_string.i"

/* If needed %extend will be used, these operators are not supported.*/
%ignore *::operator[];
%ignore *::operator=;

// For reference (doesn't work and should not be necessary):
// %rename(__add__) operator+;

// Rename
// ======
%rename(NoType) OpenSim::Geometry::None;
%rename(NoPreference) OpenSim::DisplayGeometry::None;

// Memory management
// =================
/*
A macro to facilitate adding adoptAndAppend methods to these sets.

note: ## is a "glue" operator: `a ## b` --> `ab`.
*/
%define SET_ADOPT_HELPER(NAME)
%extend OpenSim:: ## NAME ## Set {
%pythoncode %{
    def adoptAndAppend(self, a ## NAME):
        a ## NAME._markAdopted()
        return super(NAME ## Set, self).adoptAndAppend(a ## NAME)
%}
};
%enddef

// Support for pathlib.Path and any os.fspath()-compatible object
// ==============================================================
// These typemaps must appear AFTER %include "std_string.i" (above) so they
// override std_string.i's default typemaps for const std::string&.
//
// The `in` typemap converts str or path-like objects to std::string.
// The `typecheck` typemap is required so SWIG's overloaded-function dispatch
// (e.g., Model::Model(string), Model::Model(), Model::Model(Model const&))
// correctly accepts pathlib.Path in place of a plain Python string.
// Without the typecheck typemap the `in` typemap is never reached for
// overloaded methods, which is the exact bug in WIP PR #4191.
%typemap(in) std::string const & (std::string temp) {
    if (PyUnicode_Check($input)) {
        // Ordinary Python str
        const char* cstr = PyUnicode_AsUTF8($input);
        if (!cstr) SWIG_fail;
        temp = std::string(cstr);
        $1 = &temp;
    } else {
        // Try os.fspath() — accepts pathlib.Path and any __fspath__ object
        PyObject* fspath_result = PyOS_FSPath($input);
        if (fspath_result == NULL) {
            PyErr_Clear();
            %argument_fail(SWIG_TypeError, "str or path-like (os.fspath-compatible)",
                           $symname, $argnum);
        }
        const char* cstr = PyUnicode_AsUTF8(fspath_result);
        Py_DECREF(fspath_result);
        if (!cstr) SWIG_fail;
        temp = std::string(cstr);
        $1 = &temp;
    }
}
%typemap(typecheck, precedence=SWIG_TYPECHECK_STRING) std::string const & {
    // Accept str or any path-like object that implements __fspath__
    if (PyUnicode_Check($input)) {
        $1 = 1;
    } else {
        PyObject* fspath_result = PyOS_FSPath($input);
        if (fspath_result != NULL) {
            $1 = 1;
            Py_DECREF(fspath_result);
        } else {
            PyErr_Clear();
            $1 = 0;
        }
    }
}
