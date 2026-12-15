// SPDX-License-Identifier: Apache-2.0

'use strict';
'require rpc';
'require uci';
'require view';

const callServiceList = rpc.declare({
	object: 'service',
	method: 'list',
	params: ['name'],
	expect: { '': {} }
});

function getServiceStatus() {
	return L.resolveDefault(callServiceList('daed'), {}).then(function(res) {
		let isRunning = false;
		try {
			isRunning = res['daed']['instances']['daed']['running'];
		} catch (e) { }
		return isRunning;
	});
}

return view.extend({
	load: function() {
		return Promise.all([
			uci.load('daed'),
			getServiceStatus()
		]);
	},

	render: function(data) {
		const isRunning = data[1];
		const listenAddr = uci.get('daed', 'config', 'listen_addr') || '0.0.0.0:2023';
		const webport = listenAddr.split(':').slice(-1)[0] || '2023';
		const url = 'http://' + window.location.hostname + ':' + webport;

		if (!isRunning) {
			return E('div', {
				class: 'cbi-section',
				style: 'padding: 28px 20px; text-align: center;'
			}, [
				E('h3', { style: 'margin-bottom: 12px;' }, '大鹅Daed 当前未运行'),
				E('p', { style: 'margin-bottom: 18px; color: #666;' }, '请先前往「基本设置」勾选启用并保存应用后，再点击「主页」进入控制面板。'),
				E('a', {
					class: 'btn cbi-button cbi-button-apply',
					href: L.url('admin/services/daed/config')
				}, '前往基本设置')
			]);
		}

		return E('div', { style: 'width: 100%; position: relative;' }, [
			E('div', {
				style: 'display: flex; justify-content: flex-end; align-items: center; margin-bottom: 6px; gap: 8px;'
			}, [
				E('a', {
					class: 'btn cbi-button',
					href: url,
					target: '_blank',
					rel: 'noreferrer noopener',
					style: 'font-size: 12px; padding: 2px 10px;'
				}, '新标签页打开 (' + url + ')')
			]),
			E('iframe', {
				id: 'daed-dashboard-iframe',
				src: url,
				style: 'width: 100%; height: calc(100vh - 165px); min-height: 680px; border: none; border-radius: 8px; background: #fff;'
			})
		]);
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null
});
