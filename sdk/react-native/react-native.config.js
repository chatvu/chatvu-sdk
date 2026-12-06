module.exports = {
  dependency: {
    platforms: {
      android: {
        sourceDir: 'android',
        packageImportPath: 'import ai.topics.chat.react.TopicsChatPackage;',
        packageInstance: 'new TopicsChatPackage()',
      },
    },
  },
};
