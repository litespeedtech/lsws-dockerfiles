#!/usr/bin/env bash
LSWS_VERSION=''
PHP_VERSION=''
PUSH=''
CONFIG=''
TAG=''
TAG_ALIAS=''
BUILDER='litespeedtech'
REPO='litespeed'
EPACE='        '
ARCH='linux/amd64'

echow(){
    FLAG=${1}
    shift
    echo -e "\033[1m${EPACE}${FLAG}\033[0m${@}"
}

help_message(){
    echo -e "\033[1mOPTIONS\033[0m" 
    echow '-L, --lsws [VERSION] -P, --php [lsphpVERSION]'
    echo "${EPACE}${EPACE}Example: bash build.sh --lsws 6.3.5 --php lsphp85"
    echow '--push'
    echo "${EPACE}${EPACE}Example: build.sh --lsws 6.3.5 --php lsphp85 --push, will push to the dockerhub"
    echow '--tag-alias [TAG]'
    echo "${EPACE}${EPACE}Example: build.sh --lsws 6.3.5 --php lsphp85 --tag latest --tag-alias latest-lsphp85 --push"
    echow '--arch'
    echo "${EPACE}${EPACE}Example: build.sh --lsws 6.3.5 --php lsphp85 --arch linux/amd64,linux/arm64, will build image for both amd64 and arm64, otherwise linux/amd64 will be applied."        
    exit 0
}

check_input(){
    if [ -z "${1}" ]; then
        help_message
    fi
}

build_image(){
    if [ -z "${1}" ] || [ -z "${2}" ]; then
        help_message
    else
        echo "${1} ${2}"
        docker buildx build . --platform linux/amd64 --tag ${BUILDER}/${REPO}:${1}-${2} --build-arg LSWS_VERSION=${1} --build-arg PHP_VERSION=${2} --load
    fi    
}

test_image(){
    ID=$(docker run -d ${BUILDER}/${REPO}:${1}-${2})
    sleep 1
    docker exec -i ${ID} su -c 'mkdir -p /var/www/vhosts/localhost/html/ \
    && echo "<?php phpinfo();" > /var/www/vhosts/localhost/html/index.php'

    HTTP=$(docker exec -i ${ID} curl -s -o /dev/null -Ik -w "%{http_code}" http://localhost)
    HTTPS=$(docker exec -i ${ID} curl -s -o /dev/null -Ik -w "%{http_code}" https://localhost)
    docker kill ${ID}
    if [[ "${HTTP}" != "200" || "${HTTPS}" != "200" ]]; then
        echo '[X] Test failed!'
        docker exec -i ${ID} curl -v -o /dev/null -Ik -w "%{http_code}" http://localhost
        echo "http://localhost returned ${HTTP}"
        echo "https://localhost returned ${HTTPS}"
        exit 1
    else
        echo '[O] Tests passed!' 
    fi
}

push_image(){
    if [ ! -z "${PUSH}" ]; then
        if [ -f ~/.docker/litespeedtech/config.json ]; then
            CONFIG=$(echo --config ~/.docker/litespeedtech)
        fi
        local tags=()
        if [ -z "${TAG}" ]; then
            tags+=(--tag "${BUILDER}/${REPO}:${1}-${2}")
        else
            tags+=(--tag "${BUILDER}/${REPO}:${3}")
        fi
        if [ -n "${TAG_ALIAS}" ]; then
            tags+=(--tag "${BUILDER}/${REPO}:${TAG_ALIAS}")
        fi
        docker buildx build . --platform ${ARCH} "${tags[@]}" --build-arg LSWS_VERSION=${1} --build-arg PHP_VERSION=${2} --output=type=registry --push
    else
        echo 'Skip Push.'    
    fi
}

main(){
    build_image ${LSWS_VERSION} ${PHP_VERSION}
    test_image ${LSWS_VERSION} ${PHP_VERSION}
    push_image ${LSWS_VERSION} ${PHP_VERSION} ${TAG}
}

check_input ${1}
while [ ! -z "${1}" ]; do
    case ${1} in
        -[hH] | -help | --help)
            help_message
            ;;
        -[lL] | -lsws | --lsws) shift
            check_input "${1}"
            LSWS_VERSION="${1}"
            ;;
        -[pP] | -php | --php) shift
            check_input "${1}"
            PHP_VERSION="${1}"
            ;;
        -[tT] | -tag | -TAG | --tag) shift
            TAG="${1}"
            ;;
        --tag-alias) shift
            check_input "${1}"
            TAG_ALIAS="${1}"
            ;;
        -[aA] | -arch | --arch) shift
            check_input "${1}"
            ARCH="${1}"
            ;;                        
        --push )
            PUSH=true
            ;;            
        *) 
            help_message
            ;;              
    esac
    shift
done

main
