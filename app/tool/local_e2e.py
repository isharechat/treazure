"""Run this checkout's real Flutter clients with a throwaway local server and PG17."""
import base64
import os
import secrets
import subprocess
import time
import urllib.request

name = 'treazure-qa-' + secrets.token_hex(5)
postgres = name + '-pg'
server = name + '-api'
env = dict(os.environ, POSTGRES_USER='qa', POSTGRES_DB='qa',
           POSTGRES_PASSWORD=secrets.token_hex(20), JWT_SECRET=secrets.token_hex(40),
           DB_URL=f'jdbc:postgresql://{postgres}:5432/qa', DB_USER='qa')
env['SNAPSHOT_ENCRYPTION_KEY'] = base64.b64encode(secrets.token_bytes(32)).decode()
env['DB_PASSWORD'] = env['POSTGRES_PASSWORD']


def docker(*args):
    return subprocess.check_output(['docker', *args], env=env, text=True).strip()


def start(image, container, variables, flags):
    version = docker('image', 'inspect', image, '--format', '{{.Id}} {{.Created}}')
    print(image, version, flush=True)
    args = [flag for var in variables for flag in ('-e', var)]
    return docker('run', '--pull=never', '--rm', '-d', '--network', name,
                  '--name', container, *flags, *args, image)


endpoint = os.environ.get('DOCKER_HOST') or docker(
    'context', 'inspect', '--format', '{{.Endpoints.docker.Host}}')
if not endpoint.startswith('unix://'):
    raise SystemExit('Select a local Docker socket for this isolated test')
started = []
network = docker('network', 'create', name)
try:
    started.append(start('postgres:17',postgres,
                         ['POSTGRES_USER', 'POSTGRES_PASSWORD', 'POSTGRES_DB'],
                         ['--tmpfs', '/var/lib/postgresql/data:rw,size=256m']))
    for _ in range(60):
        status = subprocess.run(['docker', 'exec', postgres, 'pg_isready', '-U', 'qa'],
                                capture_output=True)
        if status.returncode == 0:
            break
        time.sleep(.5)
    else:
        raise RuntimeError('Test PG not ready')
    started.append(start('treazure-e2e-server:latest',server,
                         ['DB_URL', 'DB_USER', 'DB_PASSWORD', 'JWT_SECRET',
                          'SNAPSHOT_ENCRYPTION_KEY'], ['-p', '127.0.0.1::8080']))
    port = docker('port', server, '8080/tcp')
    if not port.startswith('127.0.0.1:'):
        raise RuntimeError('Expected a loopback-only test server')
    url = 'http://' + port
    local = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    for _ in range(90):
        try:
            with local.open(url + '/actuator/health', timeout=3) as response:
                if response.status == 200 and b'UP' in response.read():
                    break
        except OSError:
            pass
        time.sleep(.5)
    else:
        raise RuntimeError('Test server not ready')
    print('Test server healthy', flush=True)
    cases = ['test/e2e/multi_client_e2e_test.dart']
    if os.environ.get('TEST_ALL') == '1':
        cases = ['-j', '1']
    subprocess.run(['flutter', 'test', '--no-pub', '-r', 'expanded', *cases],
                   env=dict(os.environ, TREAZURE_E2E_URL=url), check=True)
finally:
    for cid in reversed(started):
        docker('stop', cid)
    docker('network', 'rm', network)
    print('Stopped isolated test containers and network', flush=True)
