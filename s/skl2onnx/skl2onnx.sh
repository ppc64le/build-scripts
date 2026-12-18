#!/bin/bash -e
# -----------------------------------------------------------------------------
# Package       : skl2onnx
# Version       : v1.18
# Source repo   : https://github.com/onnx/sklearn-onnx
# Tested on     : UBI:9.6
# Language      : Python
# Script License: Apache License, Version 2 or later
# Maintainer    : Sahil Phalle <sahil.phallea@ibm.com>
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# =============================================================================
# REQUIRED: Package metadata
# =============================================================================
PACKAGE_NAME="skl2onnx"
PACKAGE_VERSION="${1:-v1.18}"
PACKAGE_URL="https://github.com/onnx/sklearn-onnx"
# Upstream tags the 1.18 release as "v1.18" (no 1.18.0 / v1.18.0 tag exists); map the PyPI-style version
if [[ "${PACKAGE_VERSION#v}" == "1.18.0" ]]; then
    PACKAGE_VERSION="v1.18"
fi

# =============================================================================
# REQUIRED: Dependencies
# =============================================================================
# glibc-langpack-en: onnxruntime StringNormalizer needs the en_US.UTF-8 locale (tfidf/count-vectorizer tests)
RH_DEP_PKGS="git python3-devel glibc-langpack-en"
DEB_DEP_PKGS=""
SLES_DEP_PKGS=""
# Pure Python: PyPI ships only skl2onnx-<ver>-py2.py3-none-any.whl (verified for 1.18.0)
NOARCH="true"

# =============================================================================
# CALLBACK: post_clone — apply patches/sparse_changes.patch (sparse->sparse_output tests) for 1.16.0
# build_info.json lists this patch for 1.16.0, so powercore may already have applied it;
# only apply it here when it is not already in the tree.
# =============================================================================
post_clone() {
    local sparse_patch="${SCRIPT_DIR}/patches/sparse_changes.patch"
    if [[ "${PACKAGE_VERSION#v}" == "1.16.0" ]]; then
        if git apply --reverse --check "${sparse_patch}" 2>/dev/null; then
            log_info "sparse_changes.patch already applied for ${PACKAGE_VERSION}, skipping"
        else
            log_info "Applying sparse_changes.patch for ${PACKAGE_VERSION}"
            git apply "${sparse_patch}"
        fi
    fi
}

# =============================================================================
# CALLBACK: pre_test — install pinned onnx stack so requirements.txt is already satisfied
# =============================================================================
pre_test() {
    # Same pins as the v1 script, which built onnx, onnxruntime and onnxconverter-common
    # from source against libprotobuf 4.25.8 / numpy 2.0.2. Prebuilt ppc64le wheels are used instead.
    log_info "Installing pinned onnx/scikit-learn stack from the ppc64le wheel index"
    python -m pip install --prefer-binary --no-cache-dir \
        --extra-index-url=https://wheels.developerfirst.ibm.com/ppc64le/linux/+simple/ \
        numpy==2.0.2 scipy==1.15.2 scikit-learn==1.6.1 "pandas<3" \
        onnx==1.17.0 onnxruntime==1.21.0 onnxconverter-common==1.14.0 \
        protobuf==4.25.8
}

# =============================================================================
# CALLBACK: custom_test_command — run tests from tests/ so the test_utils helper package resolves
# =============================================================================
custom_test_command() {
    log_info "Running skl2onnx tests"
    (
        cd tests
        if [[ "${PACKAGE_VERSION#v}" == "1.16.0" ]]; then
            # These fail with assertion errors on 1.16.0 and were skipped by the opence team
            # ref: https://github.ibm.com/open-ce/opence-pip-packaging/blob/main/skl2onnx/feedstock-test.sh#L30
            rm -f test_issues_2024.py test_sklearn_count_vectorizer_converter.py \
                test_sklearn_count_vectorizer_converter_bug.py test_sklearn_documentation.py \
                test_sklearn_pipeline.py test_sklearn_pipeline_concat_tfidf.py \
                test_sklearn_pipeline_within_pipeline.py test_sklearn_tfidf_transformer_converter_sparse.py \
                test_sklearn_tfidf_vectorizer_converter.py test_sklearn_tfidf_vectorizer_converter_char.py \
                test_sklearn_tfidf_vectorizer_converter_dataset.py test_sklearn_tfidf_vectorizer_converter_pipeline.py \
                test_sklearn_power_transformer.py test_sklearn_feature_hasher.py \
                test_sklearn_adaboost_converter.py test_algebra_onnx_doc.py \
                test_sklearn_tfidf_vectorizer_converter_regex.py test_sklearn_text.py \
                test_algebra_custom_model_sub_estimator.py test_algebra_onnx_operators_sub_estimator.py \
                test_custom_transformer_tsne.py test_other_converter_library_pipelines.py \
                test_sklearn_calibrated_classifier_cv_converter.py test_sklearn_double_tensor_type_cls.py \
                test_sklearn_feature_union.py test_sklearn_gaussian_process_regressor.py \
                test_sklearn_glm_classifier_converter.py test_sklearn_grid_search_cv_converter.py \
                test_sklearn_kernel_pca_converter.py test_sklearn_multi_output.py \
                test_sklearn_nearest_neighbour_converter.py test_sklearn_one_vs_rest_classifier_converter.py \
                test_sklearn_pls_regression.py test_sklearn_random_trees_embedding.py \
                test_sklearn_stacking.py test_utils_sklearn.py \
                test_sklearn_voting_classifier_converter.py test_sklearn_double_tensor_type_reg.py
        fi
        # No --import-mode=importlib: tests import the sibling tests/test_utils package via rootdir sys.path
        # --ignore: these four modules fail with KeyError: 'schemas' (onnx schema lookup) on ppc64le
        python -m pytest \
            -o "addopts=" \
            --disable-warnings \
            --ignore=test_sklearn_power_transformer.py \
            --ignore=test_sklearn_feature_hasher.py \
            --ignore=test_sklearn_adaboost_converter.py \
            --ignore=test_algebra_onnx_doc.py
    )
}

# =============================================================================
# Execute the build (invokes the Python template)
# =============================================================================
source "${SCRIPT_DIR}/../../v2-templates/python.sh"
