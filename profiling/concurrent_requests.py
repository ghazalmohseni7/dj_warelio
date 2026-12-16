
import concurrent.futures
import requests

URL = "http://localhost:8000/test_connection"

def send_request(index):
    response = requests.get(URL, timeout=10)
    response.raise_for_status()

    data = response.json()
    return {
        "request": index,
        "backend_pid": data["backend_pid"],
        "thread_name": data["thread_name"],
        "thread_ident": data["thread_ident"],
    }


with concurrent.futures.ThreadPoolExecutor(max_workers=10) as executor:
    results = list(executor.map(send_request, range(10)))

for result in results:
    print(result)
# this code will show use how many  threads & connections will be created if we send 10 concurrent requests
'''

(envw1) D:\fastProject\Warelio\profiling>python concurrent_requests.py
{'request': 0, 'backend_pid': 18120, 'thread_name': 'Thread-20 (process_request_thread)', 'thread_ident': 15604}
{'request': 1, 'backend_pid': 3916, 'thread_name': 'Thread-18 (process_request_thread)', 'thread_ident': 5380}
{'request': 2, 'backend_pid': 18176, 'thread_name': 'Thread-15 (process_request_thread)', 'thread_ident': 15556}
{'request': 3, 'backend_pid': 11780, 'thread_name': 'Thread-14 (process_request_thread)', 'thread_ident': 12128}
{'request': 4, 'backend_pid': 16120, 'thread_name': 'Thread-12 (process_request_thread)', 'thread_ident': 17740}
{'request': 5, 'backend_pid': 13820, 'thread_name': 'Thread-13 (process_request_thread)', 'thread_ident': 14348}
{'request': 6, 'backend_pid': 9140, 'thread_name': 'Thread-17 (process_request_thread)', 'thread_ident': 17320}
{'request': 7, 'backend_pid': 5236, 'thread_name': 'Thread-21 (process_request_thread)', 'thread_ident': 18220}
{'request': 8, 'backend_pid': 17976, 'thread_name': 'Thread-16 (process_request_thread)', 'thread_ident': 1200}
{'request': 9, 'backend_pid': 10892, 'thread_name': 'Thread-19 (process_request_thread)', 'thread_ident': 3740}
'''
