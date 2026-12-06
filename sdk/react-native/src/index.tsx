import React from 'react';
import { requireNativeComponent, StyleSheet, type NativeSyntheticEvent, type ViewProps } from 'react-native';

export type ChatDestination = { screen: 'conversations' }
  | { screen: 'new' }
  | { screen: 'conversation'; conversationId: string };
export type ChatTheme = 'mint' | 'cobalt' | 'rose';
export type ChatFeature = 'documents' | 'photos' | 'voice' | 'realtime' | 'screen' | 'video' | 'reasoning';

export interface ChatViewProps extends ViewProps {
  baseURL: string;
  publishableKey: string;
  identityToken?: string;
  initialDestination?: ChatDestination;
  theme?: ChatTheme;
  hiddenFeatures?: readonly ChatFeature[];
  onIdentityRequired?: () => void;
  onConversationOpened?: (conversationId: string) => void;
}

interface NativeChatViewProps extends Omit<ChatViewProps, 'onConversationOpened'> {
  onConversationOpened?: (event: NativeSyntheticEvent<{ id: string }>) => void;
}

const NativeChatView = requireNativeComponent<NativeChatViewProps>('TopicsChatNative');
const styles = StyleSheet.create({ chat: { flex: 1 } });

export function ChatView({ style, onConversationOpened, ...props }: ChatViewProps): React.ReactElement {
  return (
    <NativeChatView
      {...props}
      style={[styles.chat, style]}
      onConversationOpened={onConversationOpened ? (event) => onConversationOpened(event.nativeEvent.id) : undefined}
    />
  );
}

export type TopicsChatProps = ChatViewProps;
export const TopicsChat = ChatView;
