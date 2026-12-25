/* 方块星球 · 视频自动播放与省电策略
   1. 同时具备 autoplay / muted / playsinline，保证移动端可静音自动播放；
   2. IntersectionObserver 只播放进入视口的视频，离开视口立即暂停；
   3. prefers-reduced-motion 下默认暂停并仅显示封面，用户可主动点播放；
   4. 页面切到后台时暂停全部视频；每个播放/暂停按钮均可键盘操作并带 aria-label。 */

(function () {
  'use strict';

  var videos = Array.prototype.slice.call(document.querySelectorAll('video[data-autoplay]'));
  if (!videos.length) return;

  var motionQuery = window.matchMedia ? window.matchMedia('(prefers-reduced-motion: reduce)') : null;

  function prefersReducedMotion() {
    return !!(motionQuery && motionQuery.matches);
  }

  var states = videos.map(function (video) {
    return {
      video: video,
      button: document.querySelector('.media-toggle[data-toggle="' + video.id + '"]'),
      inView: false,
      userPaused: false,
      userOptedIn: false
    };
  });

  function setButton(state, isPlaying) {
    if (!state.button) return;
    var title = state.video.getAttribute('data-title') || '演示';
    state.button.setAttribute('data-state', isPlaying ? 'playing' : 'paused');
    state.button.setAttribute(
      'aria-label',
      (isPlaying ? '暂停「' : '播放「') + title + '」演示视频'
    );
  }

  function wantsPlay(state) {
    if (state.userPaused || !state.inView || document.hidden) return false;
    if (prefersReducedMotion() && !state.userOptedIn) return false;
    return true;
  }

  function sync(state) {
    if (wantsPlay(state)) {
      var promise = state.video.play();
      if (promise && typeof promise.catch === 'function') {
        promise.catch(function () {
          setButton(state, false);
        });
      }
      setButton(state, true);
    } else {
      if (!state.video.paused) state.video.pause();
      setButton(state, false);
    }
  }

  function syncAll() {
    states.forEach(sync);
  }

  states.forEach(function (state) {
    setButton(state, !state.video.paused);

    // 浏览器自行暂停（如低电量模式）时同步按钮状态
    state.video.addEventListener('play', function () { setButton(state, true); });
    state.video.addEventListener('pause', function () { setButton(state, false); });

    if (!state.button) return;
    state.button.addEventListener('click', function () {
      if (state.video.paused) {
        state.userPaused = false;
        state.userOptedIn = true;
        sync(state);
      } else {
        state.userPaused = true;
        state.video.pause();
        setButton(state, false);
      }
    });
  });

  if ('IntersectionObserver' in window) {
    var observer = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        states.forEach(function (state) {
          if (state.video === entry.target) {
            state.inView = entry.isIntersecting;
            sync(state);
          }
        });
      });
    }, { threshold: 0.25 });

    states.forEach(function (state) { observer.observe(state.video); });
  } else {
    states.forEach(function (state) { state.inView = true; });
    syncAll();
  }

  document.addEventListener('visibilitychange', syncAll);

  if (motionQuery) {
    var onMotionChange = function () {
      states.forEach(function (state) {
        state.userOptedIn = false;
        state.userPaused = false;
      });
      syncAll();
    };
    if (motionQuery.addEventListener) {
      motionQuery.addEventListener('change', onMotionChange);
    } else if (motionQuery.addListener) {
      motionQuery.addListener(onMotionChange);
    }
  }
}());
